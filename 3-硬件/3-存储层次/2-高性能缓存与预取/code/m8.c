#include <stdio.h>
#include "sim.h"

enum { MEM_TIME = 100, BLOCK_BITS = 6, LEVELS = 2, VICTIM_TIME = 1, SPM_TIME = 4, VICTIM_MAX = 32, MSHR_MAX = 32, WINDOW_MAX = 256, CORES = 2 };

typedef struct { int valid, dirty, pf; uint32_t tag; uint64_t used; } Line;   // pf 为 1 表示这一行是预取来的，还没有被用过
typedef struct {
  int sets, ways, hit_time;
  Line *lines;
  long hits, misses;                           // 只统计处理器发出的访问，不含下级写回
} Cache;
typedef struct { uint32_t block; uint64_t done; } Mshr;   // 一次缺失：取哪个块，数据何时到达

// 步长预取器的一个表项：某条指令上次访问的地址，最近一次看到的步长，以及这个步长是否已经重复出现
typedef struct { int valid, confirmed; uint32_t pc, last; int32_t stride; } StrideEntry;

// 流缓冲：依次存放块 head、head+1、…，ready 记录各块到达的时刻。它自带存储，不占用 L1 的行和 MSHR。
enum { STREAMS = 4, DEPTH_MAX = 16, RECENT = 8 };
typedef struct { int valid; uint32_t head; uint64_t ready[DEPTH_MAX], used; } Stream;

typedef struct {                               // 每个核私有的状态：L1 缓存、受害者缓存、MSHR，以及这个核自己的时间
  Cache l1;
  Line l1_lines[512], victim_lines[VICTIM_MAX];
  Mshr mshr[MSHR_MAX];
  uint64_t next_issue, last_done, finish;      // 下一次最早的发出时刻、上一次访存的完成时刻、最后完成的时刻
  uint64_t window[WINDOW_MAX];                 // 最近各次访存的完成时刻，循环使用
  int wpos;
  StrideEntry stride_table[16];                // 以指令地址为索引的步长表
  Stream streams[STREAMS];                     // 流缓冲
  uint32_t recent[RECENT];                     // 最近几次缺失的块号，循环使用
  int nrecent;
  long accesses, merged, victim_hits, spm_accesses;
  long llc_hits, llc_misses;                   // 这个核发往末级缓存的访问中命中和缺失的次数
  long pf_issued, pf_useful, pf_late;          // 发出的预取数；被需求访问用到的预取数；其中数据还没到就被用到的预取数
} Core;

static Core core[CORES];
static Core *cur;                              // 正在处理其访存的那个核
static Line llc_lines[512 * 8];
static Cache llc = { .sets = 512, .ways = 8, .hit_time = 12, .lines = llc_lines };   // 末级缓存：256 KiB，8 路，各核共享
static int nmshr, nvictim, gap;
static int nwindow;                            // 处理器最多比最老的未完成访存多发出 nwindow 次
static int pf_kind, pf_degree;                 // 预取器的种类（0 为不预取）和预取度
static int trigger;                            // 当前这次访问是否是预取器的触发时机
static int llc_split;                          // 末级缓存前 llc_split 路给核 0，其余给核 1；0 表示不划分
static uint64_t now;                           // 递增的计数，只用来比较最近使用的先后
static uint64_t cycle;                         // 当前这次访存发出的时刻，MSHR 全满时会被推后

// 这个块是否有一次尚未完成的缺失
static Mshr *pending(uint32_t block) {
  for (int i = 0; i < nmshr; i++)
    if (cur->mshr[i].done > cycle && cur->mshr[i].block == block) return &cur->mshr[i];
  return NULL;
}

// 取一个空闲的 MSHR，没有则返回 NULL
static Mshr *free_mshr(void) {
  Mshr *e = &cur->mshr[0];
  for (int i = 1; i < nmshr; i++)
    if (cur->mshr[i].done < e->done) e = &cur->mshr[i];
  return e->done <= cycle ? e : NULL;
}

// 取一个空闲的 MSHR。全部被占用时，处理器停顿到最早的一次缺失完成。
static Mshr *allocate(void) {
  Mshr *e = free_mshr();
  if (e) return e;
  e = &cur->mshr[0];
  for (int i = 1; i < nmshr; i++)
    if (cur->mshr[i].done < e->done) e = &cur->mshr[i];
  cycle = e->done;
  return e;
}

static int access_level(int lvl, uint32_t addr, int is_write, int demand);

// 从末级缓存或主存取块 block 放进流缓冲，返回它到达的时刻
static uint64_t fetch_block(uint32_t block) {
  cur->pf_issued++;
  return cycle + access_level(1, block << BLOCK_BITS, 0, 0);
}

// 缺失的块是否在某个流缓冲的头部
static Stream *stream_head(uint32_t block) {
  for (int i = 0; i < STREAMS; i++)
    if (cur->streams[i].valid && cur->streams[i].head == block) return &cur->streams[i];
  return NULL;
}

// 把流缓冲头部的块取走：流缓冲前移一块，并在末尾补取新的一块。返回这次访问的延迟。
static int stream_take(Stream *s) {
  int wait = s->ready[0] > cycle ? (int)(s->ready[0] - cycle) : 0;   // 数据还没到就要等
  cur->pf_useful++;
  if (wait) cur->pf_late++;
  for (int i = 0; i + 1 < pf_degree; i++)
    s->ready[i] = s->ready[i + 1];
  s->ready[pf_degree - 1] = fetch_block(s->head + pf_degree);
  s->head++;
  s->used = now;
  return cur->l1.hit_time + 1 + wait;
}

// 当前核在第 lvl 级缓存里允许替换的路的范围 [*lo, *hi)。命中则可以发生在任何一路。
static void way_range(int lvl, const Cache *c, int *lo, int *hi) {
  *lo = 0; *hi = c->ways;
  if (lvl == 1 && llc_split) {
    if (cur == &core[0]) *hi = llc_split;
    else *lo = llc_split;
  }
}

// 第 lvl 级缓存换出了块 block（old 是它原来所在的行）。第 0 级先把它放进受害者缓存，
// 受害者缓存全相联，所以那里的标记就是整个块号，满了就挤出最久未用的一项。
// 被挤出的块和其他级换出的块一样，脏的要写入下一级。
static void evict(int lvl, Line old, uint32_t block) {
  if (!old.valid) return;
  if (lvl == 0 && nvictim) {
    Line *v = &cur->victim_lines[0];
    for (int i = 1; i < nvictim; i++)
      if (cur->victim_lines[i].used < v->used) v = &cur->victim_lines[i];
    Line out = *v;
    *v = (Line){ .valid = 1, .dirty = old.dirty, .tag = block, .used = now };
    old = out;
    block = out.tag;
    if (!old.valid) return;
  }
  if (old.dirty) access_level(lvl + 1, block << BLOCK_BITS, 1, 0);
}

// 访问第 lvl 级缓存，返回这次访问花的周期数。第 0 级是当前核私有的 L1，第 1 级是共享的末级缓存。
// demand 为 0 表示这是下级写回，不计入统计。
static int access_level(int lvl, uint32_t addr, int is_write, int demand) {
  if (lvl == LEVELS) return MEM_TIME;
  Cache *c = lvl == 0 ? &cur->l1 : &llc;
  uint32_t block = addr >> BLOCK_BITS;
  uint32_t index = block % c->sets, tag = block / c->sets;
  Line *set = &c->lines[index * c->ways];
  now++;
  int lo, hi;
  way_range(lvl, c, &lo, &hi);
  Line *victim = &set[lo];
  for (int w = 0; w < c->ways; w++) {
    Line *l = &set[w];
    if (l->valid && l->tag == tag) {
      Mshr *m = lvl == 0 && nmshr ? pending(block) : NULL;
      if (lvl == 0 && l->pf) {                 // 第一次用到预取来的块
        l->pf = 0;
        cur->pf_useful++;
        trigger = 1;
        if (m) cur->pf_late++;                 // 数据还没到，预取来得太晚
      }
      if (m) {                                 // 这个块已经在路上：并入那次缺失，等它的数据到达
        cur->merged++;
        int wait = (int)(m->done - cycle);
        return wait > c->hit_time ? wait : c->hit_time;
      }
      if (demand) { c->hits++; if (lvl == 1) cur->llc_hits++; }
      l->used = now;
      if (is_write) l->dirty = 1;
      return c->hit_time;
    }
    if (w >= lo && w < hi && l->used < victim->used) victim = l;
  }
  if (lvl == 0 && nvictim) {                   // 在受害者缓存里找：命中就和 L1 里要被替换的行对调
    for (int i = 0; i < nvictim; i++) {
      Line *v = &cur->victim_lines[i];
      if (v->valid && v->tag == block) {
        cur->victim_hits++;
        Line old = *victim;
        *victim = *v;                              // 受害者缓存里的块进入 L1
        victim->tag = tag;
        victim->dirty |= is_write;
        victim->used = now;
        *v = old;                                  // L1 里原来的块进入受害者缓存
        v->tag = old.tag * c->sets + index;        // 它的标记是整个块号
        v->used = now;
        return c->hit_time + VICTIM_TIME;
      }
    }
  }
  Stream *s = lvl == 0 && pf_kind == 3 ? stream_head(block) : NULL;   // 缺失的块在流缓冲的头部吗
  if (demand && !s) { c->misses++; if (lvl == 1) cur->llc_misses++; }
  if (lvl == 0 && !s) trigger = 1;
  Mshr *e = lvl == 0 && nmshr ? allocate() : NULL;
  evict(lvl, *victim, victim->tag * c->sets + index);   // 脏块写入下一级；写缓冲吸收这部分时间
  int t = s ? stream_take(s) : c->hit_time + access_level(lvl + 1, addr, 0, demand);   // 缺失时到流缓冲或下一级取块
  victim->valid = 1;
  victim->dirty = is_write;
  victim->tag = tag;
  victim->used = now;
  if (e) { e->block = block; e->done = cycle + t; }
  return t;
}

// 预取 addr 所在的块，放进 L1 并标记为预取来的。块已经在 L1 里、已经在路上、或没有空闲的 MSHR 时放弃。
static void prefetch(uint32_t addr) {
  Cache *c = &cur->l1;
  uint32_t block = addr >> BLOCK_BITS, index = block % c->sets, tag = block / c->sets;
  Line *set = &c->lines[index * c->ways], *victim = &set[0];
  for (int w = 0; w < c->ways; w++) {
    if (set[w].valid && set[w].tag == tag) return;
    if (set[w].used < victim->used) victim = &set[w];
  }
  Mshr *e = free_mshr();
  if (!e || pending(block)) return;
  now++;
  evict(0, *victim, victim->tag * c->sets + index);
  int t = access_level(1, addr, 0, 0);         // 从末级缓存或主存取块，不算作需求访问
  *victim = (Line){ .valid = 1, .pf = 1, .tag = tag, .used = now };
  e->block = block;
  e->done = cycle + t;
  cur->pf_issued++;
}

// 预取器。下一行预取器在触发时机预取这次访问的块后面的 pf_degree 个块。
// 步长预取器在每次访问时用指令地址查表：同一条指令连续两次的地址之差相同，就按这个步长预取后面的 pf_degree 个地址。
// 流预取器只看缺失：块 b 缺失时，如果最近缺失过块 b-1，就认为遇到了一个顺序的流，分配一个流缓冲预取 b 后面的 pf_degree 个块。
static void train(const Access *a) {
  uint32_t block = a->addr >> BLOCK_BITS;
  if (pf_kind == 1 && trigger)
    for (int k = 1; k <= pf_degree; k++)
      prefetch((block + k) << BLOCK_BITS);
  if (pf_kind == 2) {
    StrideEntry *t = &cur->stride_table[(a->pc >> 2) % 16];
    if (!t->valid || t->pc != a->pc) {         // 这条指令还不在表里：登记它，下次再算步长
      *t = (StrideEntry){ .valid = 1, .pc = a->pc, .last = a->addr };
      return;
    }
    int32_t stride = (int32_t)(a->addr - t->last);
    t->confirmed = stride == t->stride;
    t->stride = stride;
    t->last = a->addr;
    if (t->confirmed && stride != 0)
      for (int k = 1; k <= pf_degree; k++)
        prefetch(a->addr + (uint32_t)(k * stride));
  }
  if (pf_kind == 3 && trigger) {
    int sequential = 0;
    for (int i = 0; i < RECENT && i < cur->nrecent; i++)
      if (cur->recent[i] == block - 1) sequential = 1;
    cur->recent[cur->nrecent++ % RECENT] = block;
    if (sequential) {
      Stream *s = &cur->streams[0];
      for (int i = 1; i < STREAMS; i++)
        if (cur->streams[i].used < s->used) s = &cur->streams[i];   // 换掉最久未用的流
      s->valid = 1;
      s->head = block + 1;
      s->used = now;
      for (int i = 0; i < pf_degree; i++)
        s->ready[i] = fetch_block(block + 1 + i);
    }
  }
}

void sim_init(void) {
  gap = param("GAP", 1);
  nmshr = param("MSHRS", 16);
  nwindow = param("WINDOW", 32);
  nvictim = param("VICTIM", 0);
  llc_split = param("LLC_WAYS0", 0);
  pf_kind = param("PF", 0);
  pf_degree = param("DEGREE", 4);
  int ways = param("L1_WAYS", 4);
  for (int i = 0; i < CORES; i++)
    core[i].l1 = (Cache){ .sets = 512 / ways, .ways = ways, .hit_time = 4, .lines = core[i].l1_lines };
}

void cache_access(const Access *a) {
  cur = &core[a->core];
  cur->accesses++;
  trigger = 0;
  cycle = cur->next_issue;
  if (cycle < cur->window[cur->wpos]) cycle = cur->window[cur->wpos];   // 窗口已满：要等最老的一次访存完成
  if (a->dep && cycle < cur->last_done) cycle = cur->last_done;   // 地址要等上一次访存读出的数据
  int latency;
  if (a->addr - SPM_BASE < SPM_SIZE) {         // 便笺存储：地址直接选中存储单元，不查标记，不会缺失
    cur->spm_accesses++;
    latency = SPM_TIME;
  } else {
    latency = access_level(0, a->addr, a->is_write, 1);   // 全部 MSHR 被占用时，这里会推后 cycle
    if (nmshr && pf_kind) train(a);
  }
  uint64_t done = cycle + latency;
  cur->last_done = done;
  cur->window[cur->wpos] = done;
  cur->wpos = (cur->wpos + 1) % nwindow;
  if (done > cur->finish) cur->finish = done;
  cur->next_issue = cycle + gap;
  if (!nmshr && cur->next_issue < done) cur->next_issue = done;   // 阻塞缓存：处理器要等这次访存完成
}

void report(void) {
  for (int i = 0; i < CORES; i++) {
    Core *c = &core[i];
    if (!c->accesses) continue;
    uint64_t cycles = c->finish > c->next_issue ? c->finish : c->next_issue;
    long useful = c->pf_useful, issued = c->pf_issued, late = c->pf_late;
    long misses = c->l1.misses;                // 被预取消除的缺失是 useful，仍然发生的缺失是 misses
    double coverage = useful + misses ? (double)useful / (useful + misses) : 0;   // 被消除的缺失占没有预取时全部缺失的比例
    double accuracy = issued ? (double)useful / issued : 0;       // 被用到的预取占发出的预取的比例
    double timeliness = useful ? 1 - (double)late / useful : 0;   // 被用到的预取中数据先于需求访问到达的比例
    printf("core%d_accesses=%ld core%d_cycles=%llu core%d_l1_miss=%.4f core%d_llc_hit=%.4f core%d_merged=%ld "
           "core%d_victim_hits=%ld core%d_spm=%ld core%d_issued=%ld core%d_useful=%ld core%d_late=%ld "
           "core%d_coverage=%.4f core%d_accuracy=%.4f core%d_timely=%.4f ",
           i, c->accesses, i, (unsigned long long)cycles, i, (double)c->l1.misses / c->accesses,
           i, c->llc_hits + c->llc_misses ? (double)c->llc_hits / (c->llc_hits + c->llc_misses) : 0.0,
           i, c->merged, i, c->victim_hits, i, c->spm_accesses, i, issued, i, useful, i, late,
           i, coverage, i, accuracy, i, timeliness);
  }
  printf("\n");
}
