#include <stdio.h>
#include "sim.h"

enum { MEM_TIME = 100, BLOCK_BITS = 6, LEVELS = 2, VICTIM_TIME = 1, VICTIM_MAX = 32 };

typedef struct { int valid, dirty; uint32_t tag; uint64_t used; } Line;
typedef struct {
  int sets, ways, hit_time;
  Line *lines;
  long hits, misses;                           // 只统计处理器发出的访问，不含下级写回
} Cache;

static Line l1_lines[512], l2_lines[512 * 8], victim_lines[VICTIM_MAX];
static Cache cache[LEVELS] = {
  { .sets = 128, .ways = 4, .hit_time = 4,  .lines = l1_lines },   // L1：32 KiB，默认 4 路，命中时间 4 周期
  { .sets = 512, .ways = 8, .hit_time = 12, .lines = l2_lines },   // L2：256 KiB，8 路，命中时间 12 周期
};
static int nvictim;                            // 受害者缓存的项数，0 表示没有
static uint64_t now;                           // 递增的计数，只用来比较最近使用的先后
static long accesses, merged, victim_hits;                  // merged 是并入一次未完成的缺失的访问数
static uint64_t cycle;                         // 当前这次访存发出的时刻，MSHR 全满时会被推后
static uint64_t finish;                        // 所有访存都完成的时刻

typedef struct { uint32_t block; uint64_t done; } Mshr;   // 一次缺失：取哪个块，数据何时到达
enum { MSHR_MAX = 32 };
static Mshr mshr[MSHR_MAX];
static int nmshr;                              // MSHR 的个数，0 表示阻塞缓存

// 这个块是否有一次尚未完成的缺失
static Mshr *pending(uint32_t block) {
  for (int i = 0; i < nmshr; i++)
    if (mshr[i].done > cycle && mshr[i].block == block) return &mshr[i];
  return NULL;
}

// 取一个空闲的 MSHR。全部被占用时，处理器停顿到最早的一次缺失完成。
static Mshr *allocate(void) {
  Mshr *e = &mshr[0];
  for (int i = 1; i < nmshr; i++)
    if (mshr[i].done < e->done) e = &mshr[i];
  if (e->done > cycle) cycle = e->done;
  return e;
}

static int access_level(int lvl, uint32_t addr, int is_write, int demand);

// 第 lvl 级缓存换出了块 block（old 是它原来所在的行）。第 0 级先把它放进受害者缓存，
// 受害者缓存全相联，所以那里的标记就是整个块号，满了就挤出最久未用的一项。
// 被挤出的块和其他级换出的块一样，脏的要写入下一级。
static void evict(int lvl, Line old, uint32_t block) {
  if (!old.valid) return;
  if (lvl == 0 && nvictim) {
    Line *v = &victim_lines[0];
    for (int i = 1; i < nvictim; i++)
      if (victim_lines[i].used < v->used) v = &victim_lines[i];
    Line out = *v;
    *v = (Line){ .valid = 1, .dirty = old.dirty, .tag = block, .used = now };
    old = out;
    block = out.tag;
    if (!old.valid) return;
  }
  if (old.dirty) access_level(lvl + 1, block << BLOCK_BITS, 1, 0);
}

// 访问第 lvl 级缓存，返回这次访问花的周期数。demand 为 0 表示这是下级写回，不计入统计。
static int access_level(int lvl, uint32_t addr, int is_write, int demand) {
  if (lvl == LEVELS) return MEM_TIME;
  Cache *c = &cache[lvl];
  uint32_t block = addr >> BLOCK_BITS;
  uint32_t index = block % c->sets, tag = block / c->sets;
  Line *set = &c->lines[index * c->ways];
  now++;
  Line *victim = &set[0];
  for (int w = 0; w < c->ways; w++) {
    Line *l = &set[w];
    if (l->valid && l->tag == tag) {
      Mshr *m = lvl == 0 && nmshr ? pending(block) : NULL;
      if (m) {                                 // 这个块已经在路上：并入那次缺失，等它的数据到达
        merged++;
        int wait = (int)(m->done - cycle);
        return wait > c->hit_time ? wait : c->hit_time;
      }
      if (demand) c->hits++;
      l->used = now;
      if (is_write) l->dirty = 1;
      return c->hit_time;
    }
    if (l->used < victim->used) victim = l;
  }
  if (lvl == 0 && nvictim) {                   // 在受害者缓存里找：命中就和 L1 里要被替换的行对调
    for (int i = 0; i < nvictim; i++) {
      Line *v = &victim_lines[i];
      if (v->valid && v->tag == block) {
        victim_hits++;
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
  if (demand) c->misses++;
  Mshr *e = lvl == 0 && nmshr ? allocate() : NULL;
  evict(lvl, *victim, victim->tag * c->sets + index);   // 脏块写入下一级；写缓冲吸收这部分时间
  int t = c->hit_time + access_level(lvl + 1, addr, 0, demand);   // 缺失时到下一级取块
  victim->valid = 1;
  victim->dirty = is_write;
  victim->tag = tag;
  victim->used = now;
  if (e) { e->block = block; e->done = cycle + t; }
  return t;
}

static int gap;                                // 处理器发出相邻两次访存之间至少相隔的周期数
static uint64_t next_issue;                    // 处理器下一次最早可以发出访存的时刻
static uint64_t last_done;                     // 上一次访存完成的时刻
enum { WINDOW_MAX = 256 };
static uint64_t window[WINDOW_MAX];            // 最近各次访存的完成时刻，循环使用
static int nwindow, wpos;                      // 处理器最多比最老的未完成访存多发出 nwindow 次

void sim_init(void) {
  gap = param("GAP", 1);
  nmshr = param("MSHRS", 16);
  nwindow = param("WINDOW", 32);
  nvictim = param("VICTIM", 0);
  cache[0].ways = param("L1_WAYS", 4);         // 总容量不变，路数改变时组数随之改变
  cache[0].sets = 512 / cache[0].ways;
}

void cache_access(const Access *a) {
  accesses++;
  cycle = next_issue;
  if (cycle < window[wpos]) cycle = window[wpos];         // 窗口已满：要等最老的一次访存完成
  if (a->dep && cycle < last_done) cycle = last_done;     // 地址要等上一次访存读出的数据
  int latency = access_level(0, a->addr, a->is_write, 1);   // 全部 MSHR 被占用时，这里会推后 cycle
  uint64_t done = cycle + latency;
  last_done = done;
  window[wpos] = done;
  wpos = (wpos + 1) % nwindow;
  if (done > finish) finish = done;
  next_issue = cycle + gap;
  if (!nmshr && next_issue < done) next_issue = done;     // 阻塞缓存：处理器要等这次访存完成
}

void report(void) {
  uint64_t cycles = finish > next_issue ? finish : next_issue;
  printf("accesses=%ld cycles=%llu l1_miss=%.4f l2_miss=%.4f merged=%ld victim_hits=%ld\n", accesses,
         (unsigned long long)cycles, (double)cache[0].misses / accesses,
         (double)cache[1].misses / cache[0].misses, merged, victim_hits);
}
