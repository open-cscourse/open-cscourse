// 这层接口的实现，各步共用，一行不改。它是 5.3.2 那台模型机加上两条新指令：
// 一条矩阵乘累加指令占一个发射槽、做 16×16×16 次乘加、占住张量单元 MMA_II 拍；
// 一条片段装载指令占一个发射槽，一次从共享存储读走一块 16×16，按存储体冲突计价。
// 一个线程束的 32 条通道各持有片段的八分之一，所以矩阵乘累加要把 32 条通道的片段拼回矩阵
// 才算得出来；模拟器为此每一轮跑两趟，第一趟收齐各通道的片段，第二趟才真的算。
#include "tc.h"

Stat hw;
Ctx *cu;
char note[256];

enum { K_LD, K_ST, K_SLD, K_SST, K_MAD, K_BAR, K_LDM, K_MMA };
enum { M_PROBE, M_COLLECT, M_COMPUTE };
enum { MAXMMA = 64 };            // 一条线程束在一个块里最多发多少条矩阵乘累加指令

typedef struct { unsigned char kind; long a, b; } Op;
typedef struct { Op *op; long n, cap; } Trace;

typedef struct {                 // 一条线程束指令：这一位置上各活跃通道的地址
  unsigned char kind;
  int act;
  long a[WARP], b;
} Inst;

typedef struct {                 // 一个线程束槽位
  Inst *ins;
  long ni, pc;
  long nxt, res, alu;
  int blk, seq, live;
} Warp;

typedef struct { int nwarp, base, done, waiting, rel, live; } Blk;

static uint32_t dram[3 * NN * NN];
static uint32_t *snap[MAXPH + 1];
typedef struct { int ph; long i; uint32_t v; } Wr;
static Wr *wlog;                 // 这一趟里对共享存储的全部写入，跑完才一起落进快照
static long wn, wcap;
static Trace tr[BLK_THR];
static Ctx ctx;
static int rec, ph, maxph, mode;
static long smem;
static Frag fa[BLK_THR][MAXMMA], fb[BLK_THR][MAXMMA];
static int mcnt;                 // 当前线程已经发出的矩阵乘累加指令条数

// ---- 设备侧的访问：记下轨迹，再按线程的语义真的算一遍 ----

static void push(int kind, long a, long b) {
  if (!rec) return;
  Trace *t = &tr[ctx.idx];
  if (t->n == t->cap) {
    t->cap = t->cap ? t->cap * 2 : 128;
    t->op = realloc(t->op, (size_t)t->cap * sizeof(Op));
  }
  t->op[t->n].kind = (unsigned char)kind;
  t->op[t->n].a = a;
  t->op[t->n].b = b;
  t->n++;
}

uint32_t ld(const uint32_t *p, long i) {
  push(K_LD, (p - dram + i) * ELEM, 0);
  return p[i];
}

void st(uint32_t *p, long i, uint32_t v) {
  push(K_ST, (p - dram + i) * ELEM, 0);
  if (rec) p[i] = v;
}

// 共享存储按相位保存快照：第 ph 个相位读到的是相位不晚于 ph 的那些写入的结果。块里的线程
// 是一个接一个跑完的，所以一趟里的写入先记进日志，跑完再按相位先后落进各级快照；同一个字
// 在两个相位被写过时（尾声复用装载用的那块空间就是这样），晚的那个相位说了算。
// 收集片段的那一趟不写，免得把尚未算对的累加器写进快照。
uint32_t sh_ld(long i) {
  push(K_SLD, i, 0);
  return snap[ph][i];
}

void sh_st(long i, uint32_t v) {
  push(K_SST, i, 0);
  if (mode == M_COLLECT) return;
  if (wn == wcap) {
    wcap = wcap ? wcap * 2 : 4096;
    wlog = realloc(wlog, (size_t)wcap * sizeof(Wr));
  }
  wlog[wn].ph = ph;
  wlog[wn].i = i;
  wlog[wn].v = v;
  wn++;
}

uint32_t mad(uint32_t acc, uint32_t a, uint32_t b) {
  push(K_MAD, 0, 0);
  return acc + a * b;
}

void __syncthreads(void) {
  push(K_BAR, 0, 0);
  if (++ph > MAXPH) { printf("TOO MANY BARRIERS\n"); exit(1); }
  if (ph > maxph) maxph = ph;
}

int lane(void) { return ctx.idx % WARP; }

// 片段在通道上的布局，按 PTX 为 m16n8k16 规定的规则写成，N 维从 8 补到 16
void frag_pos_a(int l, int s, int *r, int *c) {
  int g = l / 4, t = l % 4;
  *r = g + ((s >> 1) & 1) * 8;
  *c = 2 * t + (s & 1) + (s >> 2) * 8;
}

void frag_pos_b(int l, int s, int *r, int *c) {
  int g = l / 4, t = l % 4;
  *r = 2 * t + (s & 1) + ((s >> 1) & 1) * 8;
  *c = g + (s >> 2) * 8;
}

static Frag ldm(long base, long stride, void (*pos)(int, int, int *, int *)) {
  Frag f;
  push(K_LDM, base, stride);
  for (int s = 0; s < 8; s++) {
    int r, c;
    pos(lane(), s, &r, &c);
    f.x[s] = snap[ph][base + (long)r * stride + c];
  }
  return f;
}

Frag ldm_a(long base, long stride) { return ldm(base, stride, frag_pos_a); }
Frag ldm_b(long base, long stride) { return ldm(base, stride, frag_pos_b); }

void mma(Frag *d, const Frag *a, const Frag *b) {
  push(K_MMA, 0, 0);
  int w = ctx.idx / WARP;
  if (mcnt >= MAXMMA) { printf("TOO MANY MMA\n"); exit(1); }
  fa[ctx.idx][mcnt] = *a;
  fb[ctx.idx][mcnt] = *b;
  if (mode != M_PROBE && mode != M_COLLECT) {
    uint32_t A[MT][MT] = {{0}}, B[MT][MT] = {{0}};
    for (int l = 0; l < WARP; l++)
      for (int s = 0; s < 8; s++) {
        int r, c;
        frag_pos_a(l, s, &r, &c);
        A[r][c] = fa[w * WARP + l][mcnt].x[s];
        frag_pos_b(l, s, &r, &c);
        B[r][c] = fb[w * WARP + l][mcnt].x[s];
      }
    for (int s = 0; s < 8; s++) {
      int r, c;
      frag_pos_a(lane(), s, &r, &c);
      uint32_t acc = 0;
      for (int k = 0; k < MT; k++) acc += A[r][k] * B[k][c];
      d->x[s] += acc;
    }
  }
  mcnt++;
}

// ---- 硬件侧的计价，与 5.3.1、5.3.2 相同 ----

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

// 共享存储的访问代价：最拥挤的那个存储体上有几个互不相同的地址，一拍只服务一个
static int banks(const long *a, int n) {
  int worst = 1;
  for (int b = 0; b < BANKS; b++) {
    long seen[MT * MT];
    int m = 0;
    for (int l = 0; l < n; l++) {
      if (a[l] % BANKS != b) continue;
      int dup = 0;
      for (int k = 0; k < m; k++) if (seen[k] == a[l]) { dup = 1; break; }
      if (!dup) seen[m++] = a[l];
    }
    if (m > worst) worst = m;
  }
  return worst;
}

// 一条片段装载指令摸到的是一块 16×16 的 256 个字，按同一条存储体规则计价
static int ldm_banks(long base, long stride) {
  long a[MT * MT];
  for (int r = 0; r < MT; r++)
    for (int c = 0; c < MT; c++) a[r * MT + c] = base + (long)r * stride + c;
  return banks(a, MT * MT);
}

// ---- 把一个线程块跑成一串线程束指令 ----

static Kernel kf;
static Arg karg;
static dim3 kgrid, kblock;
static int nthr, nwarp;

static void commit(void) {         // 把这一趟记下的写入按相位先后落进各级快照
  for (int q = 0; q <= maxph; q++)
    for (long k = 0; k < wn; k++)
      if (wlog[k].ph == q)
        for (int p = q; p <= MAXPH; p++) snap[p][wlog[k].i] = wlog[k].v;
  wn = 0;
}

static void one_pass(dim3 bid, int record, int md) {
  rec = record;
  mode = md;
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
    mcnt = 0;
    kf(karg);
  }
  commit();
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
    ins[i].b = 0;
    for (int l = 0; l < WARP; l++) {
      int t = w * WARP + l;
      if (t >= nthr || i >= tr[t].n) continue;
      if (ins[i].act == 0) { ins[i].kind = tr[t].op[i].kind; ins[i].b = tr[t].op[i].b; }
      else if (ins[i].kind != tr[t].op[i].kind) { printf("DIVERGED\n"); exit(1); }
      ins[i].a[ins[i].act++] = tr[t].op[i].a;
    }
  }
  *ni = n;
  return ins;
}

// ---- 一个流多处理器 ----

static Warp sl[SLOTS];
static char busy[SLOTS];
static Blk bk[MAX_BLK];
static long port_free, smem_free, mma_free;
static int resident;

static void admit(int b, long cycle) {
  int slot = -1, bi = -1;
  for (int i = 0; i < MAX_BLK; i++) if (!bk[i].live) { bi = i; break; }
  for (int s = 0; s + nwarp <= SLOTS; s++) {
    int ok = 1;
    for (int k = 0; k < nwarp; k++) if (busy[s + k]) { ok = 0; break; }
    if (ok) { slot = s; break; }
  }
  if (slot < 0 || bi < 0) { printf("NO SLOT\n"); exit(1); }
  dim3 bid = { b % kgrid.x, (b / kgrid.x) % kgrid.y, b / (kgrid.x * kgrid.y) };
  one_pass(bid, 0, M_PROBE);                        // 探一趟，数出有几个屏障
  for (int p = 1; p <= maxph; p++) {                // 一轮两趟：先收片段，再算一遍
    one_pass(bid, 0, M_COLLECT);
    one_pass(bid, 0, M_COMPUTE);
  }
  one_pass(bid, 0, M_COLLECT);
  for (int t = 0; t < nthr; t++) tr[t].n = 0;
  one_pass(bid, 1, M_COMPUTE);                      // 最后一趟才记轨迹、才回写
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
  if (k == K_MMA) return c >= w->res && c >= w->alu && c >= mma_free;
  if (k == K_MAD || k == K_ST || k == K_SST) return c >= w->res && c >= w->alu;
  return 1;                                         // 取数与片段装载的地址不依赖前面的结果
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
  if (b->done == b->nwarp) {
    for (int k = 0; k < b->nwarp; k++) busy[b->base + k] = 0;
    b->live = 0;
  }
}

static void issue(Warp *w, long c) {
  Inst *q = &w->ins[w->pc];
  hw.insts++;
  if (q->kind == K_LD || q->kind == K_ST) {
    int t = coalesce(q->a, q->act);
    long s = c > port_free ? c : port_free;
    port_free = s + t;
    hw.trans += t;
    if (q->kind == K_LD) {
      hw.gld += t;
      if (s + t + LAT_MEM > w->res) w->res = s + t + LAT_MEM;
    }
  } else if (q->kind == K_SLD || q->kind == K_SST) {
    int k = banks(q->a, q->act);
    long s = c > smem_free ? c : smem_free;
    smem_free = s + k;
    hw.bank_cyc += k;
    if (q->kind == K_SLD && s + k > w->res) w->res = s + k;
  } else if (q->kind == K_LDM) {
    int k = ldm_banks(q->a[0], q->b);
    long s = c > smem_free ? c : smem_free;
    smem_free = s + k;
    hw.bank_cyc += k;
    if (s + k > w->res) w->res = s + k;
  } else if (q->kind == K_MMA) {
    hw.mma++;
    hw.macs += MMA_MAC;
    mma_free = c + MMA_II;                           // 张量单元每 MMA_II 拍接收一条
    w->res = 0;
    w->alu = c + LAT_MMA;                            // 下一条累加到同一片段的指令要等它
  } else if (q->kind == K_MAD) {
    hw.macs += q->act;
    w->res = 0;
    w->alu = c + LAT_ALU;
  } else {
    w->seq++;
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
    for (int t = 0; t < ng && pick < 0; t++) {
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
           " smem=%ld bytes=%ld ai=%.3f mac/cyc=%.1f",
           kgrid.x, kgrid.y, kblock.x, kblock.y, nwarp, resident,
           (double)resident * nwarp / SLOTS, smem * ELEM, hw.trans * (long)SECTOR,
           (double)NN * NN * NN / (double)(hw.trans * SECTOR),
           (double)hw.macs / (double)hw.cycles);
}

Arg dev_arg(void) {
  Arg g = { dram, dram + NN * NN, dram + 2 * NN * NN, NN };
  return g;
}

void dev_init(void) {
  for (long i = 0; i < NN; i++)
    for (long k = 0; k < NN; k++) dram[i * NN + k] = ma(i, k);
  for (long k = 0; k < NN; k++)
    for (long j = 0; j < NN; j++) dram[NN * NN + k * NN + j] = mb(k, j);
  memset(dram + 2 * NN * NN, 0, sizeof(uint32_t) * NN * NN);
}
