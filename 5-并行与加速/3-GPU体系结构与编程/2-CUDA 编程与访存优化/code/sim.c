// 这层接口的实现，各步共用，一行不改。做三件事：
// 一、把一个线程块里每个线程跑一遍，记下它发出的取数、回写、共享存储访问、乘加与屏障；
// 二、按 threadIdx.x 最快的次序把线程切成线程束，同一位置上 32 条通道的地址凑成一条指令；
// 三、把这些指令喂给一个周期级的流多处理器：两级轮转的调度器、一条访存端口、一块按
//     存储体划分的共享存储、块内屏障，再按常驻块数决定同时有多少条线程束可以调度。
// 事务数与存储体冲突的计价规则与 5.3.1 的模型机相同，这里照搬不改。
#include "cuda.h"

Stat hw;
Ctx *cu;
char note[256];

enum { K_LD, K_ST, K_SLD, K_SST, K_MAD, K_BAR };

typedef struct { unsigned char kind; long a; } Op;
typedef struct { Op *op; long n, cap; } Trace;

typedef struct {                 // 一条线程束指令：这一位置上各活跃通道的地址
  unsigned char kind;
  int act;
  long a[WARP];
} Inst;

typedef struct {                 // 一个线程束槽位
  Inst *ins;
  long ni, pc;
  long nxt, res, alu;            // 下一条最早可发射的拍、访存结果到达的拍、乘加结果到达的拍
  int blk, seq, live;
} Warp;

typedef struct {                 // 一个常驻的线程块
  int nwarp, base, done, waiting, rel, live;
} Blk;

static uint32_t dram[3 * NN * NN];
static uint32_t *snap[MAXPH + 1];
static Trace tr[BLK_THR];
static Ctx ctx;
static int rec, ph, maxph;
static long smem;                // 这个核函数每块要用的共享存储字数

// ---- 设备侧的访问：记下轨迹，再按线程的语义真的算一遍 ----

static void push(int kind, long a) {
  if (!rec) return;
  Trace *t = &tr[ctx.idx];
  if (t->n == t->cap) {
    t->cap = t->cap ? t->cap * 2 : 128;
    t->op = realloc(t->op, (size_t)t->cap * sizeof(Op));
  }
  t->op[t->n].kind = (unsigned char)kind;
  t->op[t->n].a = a;
  t->n++;
}

uint32_t ld(const uint32_t *p, long i) {
  push(K_LD, (p - dram + i) * ELEM);
  return p[i];
}

void st(uint32_t *p, long i, uint32_t v) {
  push(K_ST, (p - dram + i) * ELEM);
  if (rec) p[i] = v;
  return;
}

// 共享存储按相位保存快照：第 ph 个相位读到的是前面所有相位写进去的值。块内的线程是
// 一个接一个跑完的，没有快照就会读到别的线程下一个相位才写进去的值。
uint32_t sh_ld(long i) {
  push(K_SLD, i);
  return snap[ph][i];
}

void sh_st(long i, uint32_t v) {
  push(K_SST, i);
  for (int p = ph; p <= MAXPH; p++) snap[p][i] = v;
}

uint32_t mad(uint32_t acc, uint32_t a, uint32_t b) {
  push(K_MAD, 0);
  return acc + a * b;
}

void __syncthreads(void) {
  push(K_BAR, 0);
  if (++ph > MAXPH) { printf("TOO MANY BARRIERS\n"); exit(1); }
  if (ph > maxph) maxph = ph;
}

// ---- 硬件侧的计价，与 5.3.1 的模型机相同 ----

// 合并器：把活跃通道的字节地址归到 32 字节的事务里，数出互不相同的事务有几个。
static int coalesce(const long *a, int act) {
  long sec[WARP];
  int n = 0;
  for (int l = 0; l < act; l++) {
    long s = a[l] / SECTOR;
    int seen = 0;
    for (int k = 0; k < n; k++) if (sec[k] == s) { seen = 1; break; }
    if (!seen) sec[n++] = s;
  }
  return n ? n : 1;
}

// 共享存储的访问代价：最拥挤的那个存储体上有几个互不相同的地址，一拍只服务一个；
// 落在同一个地址上的通道由硬件广播，不算冲突。
static int conflict(const long *a, int act) {
  int worst = 1;
  for (int b = 0; b < BANKS; b++) {
    long seen[WARP];
    int n = 0;
    for (int l = 0; l < act; l++) {
      if (a[l] % BANKS != b) continue;
      int dup = 0;
      for (int k = 0; k < n; k++) if (seen[k] == a[l]) { dup = 1; break; }
      if (!dup) seen[n++] = a[l];
    }
    if (n > worst) worst = n;
  }
  return worst;
}

// ---- 把一个线程块跑成一串线程束指令 ----

static Kernel kf;
static Arg karg;
static dim3 kgrid, kblock;
static int nthr, nwarp;

// 跑一趟：每个线程从头跑到尾。共享存储的快照要一趟一趟才变对——第 p 趟跑完，第 p 个
// 相位里写进共享存储的值就对了，所以一共要跑 maxph+1 趟，最后一趟才记轨迹、才回写。
static void one_pass(dim3 bid, int record) {
  rec = record;
  for (int t = 0; t < nthr; t++) {
    ctx.idx = t;
    ctx.tid.x = t % kblock.x;
    ctx.tid.y = (t / kblock.x) % kblock.y;
    ctx.tid.z = t / (kblock.x * kblock.y);
    ctx.bid = bid;
    ctx.bdim = kblock;
    ctx.gdim = kgrid;
    cu = &ctx;
    ph = 0;
    kf(karg);
  }
}

static Inst *build_warp(int w, long *ni) {
  long n = 0;
  for (int l = 0; l < WARP; l++) {
    int t = w * WARP + l;
    if (t < nthr && tr[t].n > n) n = tr[t].n;
  }
  Inst *ins = n ? malloc((size_t)n * sizeof(Inst)) : NULL;
  for (long i = 0; i < n; i++) {
    ins[i].kind = K_MAD;
    ins[i].act = 0;
    for (int l = 0; l < WARP; l++) {
      int t = w * WARP + l;
      if (t >= nthr || i >= tr[t].n) continue;      // 这条通道已经退出或者根本不存在
      if (ins[i].act == 0) ins[i].kind = tr[t].op[i].kind;
      else if (ins[i].kind != tr[t].op[i].kind) { printf("DIVERGED\n"); exit(1); }
      ins[i].a[ins[i].act++] = tr[t].op[i].a;
    }
  }
  *ni = n;
  return ins;
}

// ---- 一个流多处理器 ----

static Warp sl[SLOTS];
static char busy[SLOTS];         // 槽位被占着，一个块的槽位到整块做完才一起放开
static Blk bk[MAX_BLK];
static long port_free, smem_free;
static int resident;             // 按资源算出来的常驻线程块数

static void admit(int b, long cycle) {
  int slot = -1, bi = -1;
  for (int i = 0; i < MAX_BLK; i++) if (!bk[i].live) { bi = i; break; }
  for (int s = 0; s + nwarp <= SLOTS; s++) {       // 一个块的线程束要在槽位里连着放下
    int ok = 1;
    for (int k = 0; k < nwarp; k++) if (busy[s + k]) { ok = 0; break; }
    if (ok) { slot = s; break; }
  }
  if (slot < 0 || bi < 0) { printf("NO SLOT\n"); exit(1); }
  dim3 bid = { b % kgrid.x, (b / kgrid.x) % kgrid.y, b / (kgrid.x * kgrid.y) };
  for (int t = 0; t < nthr; t++) tr[t].n = 0;
  one_pass(bid, 0);                                 // 探一趟，数出有几个屏障
  for (int p = 1; p <= maxph; p++) {
    for (int t = 0; t < nthr; t++) tr[t].n = 0;
    one_pass(bid, p == maxph);
  }
  if (maxph == 0) { for (int t = 0; t < nthr; t++) tr[t].n = 0; one_pass(bid, 1); }
  bk[bi] = (Blk){ nwarp, slot, 0, 0, 0, 1 };
  for (int k = 0; k < nwarp; k++) {
    busy[slot + k] = 1;
    Warp *w = &sl[slot + k];
    w->ins = build_warp(k, &w->ni);
    w->pc = 0;
    w->nxt = cycle;
    w->res = w->alu = 0;
    w->blk = bi;
    w->seq = 0;
    w->live = 1;
    if (w->ni == 0) { w->live = 0; free(w->ins); bk[bi].done++; }
    else if (w->ins[0].kind == K_BAR) bk[bi].waiting++;
  }
  if (bk[bi].waiting + bk[bi].done == bk[bi].nwarp) { bk[bi].rel++; bk[bi].waiting = 0; }
}

static int ready(Warp *w, long c) {
  if (!w->live || c < w->nxt) return 0;
  int k = w->ins[w->pc].kind;
  if (k == K_BAR) return w->seq < bk[w->blk].rel;
  if (k == K_MAD || k == K_ST || k == K_SST) return c >= w->res && c >= w->alu;
  return 1;                                         // 取数的地址不依赖前面的结果
}

static void advance(Warp *w, long c) {
  Blk *b = &bk[w->blk];
  w->nxt = c + 1;
  if (++w->pc >= w->ni) {
    w->live = 0;
    free(w->ins);
    b->done++;
  } else if (w->ins[w->pc].kind == K_BAR) {
    b->waiting++;
  }
  if (b->waiting && b->waiting + b->done == b->nwarp) { b->rel++; b->waiting = 0; }
  if (b->done == b->nwarp) {                        // 整块做完，资源才一起放开
    for (int k = 0; k < b->nwarp; k++) busy[b->base + k] = 0;
    b->live = 0;
  }
}

static void issue(Warp *w, long c) {
  Inst *q = &w->ins[w->pc];
  hw.insts++;
  hw.lane_ops += q->act;
  if (q->kind == K_LD || q->kind == K_ST) {
    int t = coalesce(q->a, q->act);
    long s = c > port_free ? c : port_free;          // 端口每拍只送得出一个事务
    port_free = s + t;
    hw.trans += t;
    if (q->kind == K_LD) {
      hw.gld += t;
      if (s + t + LAT_MEM > w->res) w->res = s + t + LAT_MEM;
    }
  } else if (q->kind == K_SLD || q->kind == K_SST) {
    int k = conflict(q->a, q->act);
    long s = c > smem_free ? c : smem_free;
    smem_free = s + k;
    hw.bank_cyc += k;
    if (q->kind == K_SLD && s + k > w->res) w->res = s + k;
  } else if (q->kind == K_MAD) {
    hw.macs += q->act;
    w->res = 0;
    w->alu = c + LAT_ALU;                            // 下一条乘加要等这一条的结果
  } else {
    w->seq++;                                        // 过屏障
  }
  advance(w, c);
}

void launch(Kernel f, dim3 grid, dim3 block, long smem_words, Arg g) {
  kf = f;
  karg = g;
  kgrid = grid;
  kblock = block;
  smem = smem_words;
  nthr = block.x * block.y * block.z;
  nwarp = (nthr + WARP - 1) / WARP;
  if (nthr > BLK_THR || smem > SMEM) { printf("BLOCK TOO BIG\n"); exit(1); }
  for (int p = 0; p <= MAXPH; p++) {
    snap[p] = realloc(snap[p], (size_t)(smem ? smem : 1) * sizeof(uint32_t));
    memset(snap[p], 0, (size_t)(smem ? smem : 1) * sizeof(uint32_t));
  }
  // 常驻块数由线程束槽位、线程数、共享存储、每个流多处理器的块数上限里最紧的一个决定
  int by_slot = SLOTS / nwarp, by_thr = MAX_THR / nthr;
  int by_smem = smem ? (int)(SMEM / smem) : MAX_BLK;
  resident = by_slot < by_thr ? by_slot : by_thr;
  if (by_smem < resident) resident = by_smem;
  if (MAX_BLK < resident) resident = MAX_BLK;
  if (resident < 1) { printf("BLOCK DOES NOT FIT\n"); exit(1); }

  long nblk = (long)grid.x * grid.y * grid.z, next = 0, cycle = 0;
  int cg = 0, rr = 0, ng = SLOTS / GROUP;
  int inflight = 0;
  while (next < nblk || inflight > 0) {
    while (next < nblk && inflight < resident) { admit((int)next++, cycle); inflight++; }
    int pick = -1;
    for (int t = 0; t < ng && pick < 0; t++) {       // 先在当前分组里找，找不到再换一组
      int gi = (cg + t) % ng;
      for (int k = 0; k < GROUP; k++) {
        int s = gi * GROUP + (rr + k) % GROUP;
        if (ready(&sl[s], cycle)) { pick = s; cg = gi; break; }
      }
    }
    if (pick < 0) hw.idle++;
    else { rr = (pick % GROUP) + 1; issue(&sl[pick], cycle); }
    inflight = 0;
    for (int i = 0; i < MAX_BLK; i++) if (bk[i].live) inflight++;
    cycle++;
  }
  hw.cycles = cycle;
}

void device_sync(void) {
  snprintf(note, sizeof note, "grid=%dx%d block=%dx%d warps/blk=%d resident=%d occ=%.3f"
           " smem=%ld bytes=%ld ai=%.3f",
           kgrid.x, kgrid.y, kblock.x, kblock.y, nwarp, resident,
           (double)resident * nwarp / SLOTS, smem * ELEM, hw.trans * (long)SECTOR,
           (double)NN * NN * NN / (double)(hw.trans * SECTOR));
}

// ---- 主机侧的数据 ----

Arg dev_arg(void) {
  Arg g = { dram, dram + NN * NN, dram + 2 * NN * NN, NN };
  return g;
}

void dev_init(int a_colmajor) {
  for (long i = 0; i < NN; i++)
    for (long k = 0; k < NN; k++)
      dram[a_colmajor ? k * NN + i : i * NN + k] = ma(i, k);
  for (long k = 0; k < NN; k++)
    for (long j = 0; j < NN; j++) dram[NN * NN + k * NN + j] = mb(k, j);
  memset(dram + 2 * NN * NN, 0, sizeof(uint32_t) * NN * NN);
}
