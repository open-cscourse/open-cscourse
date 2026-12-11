// 第 4 步：把分块参数和循环次序变成可以搜索的配置。程序与第 3 步同构，只是三块便笺按运行
// 时给定的尺寸切，装不下就报错退出，供 tune.py 扫描。
// 用法为 ./p4 <由外到内的三个维度，如 cpi> <一块的输出通道数> <输出位置块边长> <一块的输入通道数>。
#include <string.h>
#include <stdlib.h>
#include "kernel.h"
#include "runtime.h"

enum { NSEQ = 512 };
static int tco = N, tp = 14, tci = CI;         // 这次要测的配置
static int nco, nx, np, nci, iw, iblk, wblk, oblk;
static char order[4] = "cpi";                  // 由外到内的三个维度

__nram__ int32_t nin[NRAM_SIZE / ELEM];        // 便笺按最大容量声明，缓冲区从里面切
__wram__ int32_t nwt[WRAM_SIZE / ELEM];
__oram__ int32_t nout[ORAM_SIZE / ELEM];

#define IDX_I(y, x, ci) (((y) * iw + (x)) * tci + (ci))
#define IDX_W(co, ky, kx, ci) ((((co) * KH + (ky)) * KW + (kx)) * tci + (ci))

typedef struct { int co_t, p_t, ci_t, wb, ib, ob, fresh; } Blk;
static Blk seq[NSEQ];
static int nseq, wcur, icur, ocur;
static int last_w = -1, last_i = -1, last_o = -1;
static int visited[CO][HO];                    // 哪些输出块已经算过一部分

static void load_w(int buf, int co_t, int ci_t) {
  __memcpy_2d_async(&nwt[buf * wblk], (long)tci * ELEM, &wgt[co_t * tco][0][0][ci_t * tci],
                    (long)CI * ELEM, (long)tci * ELEM, (long)tco * KH * KW, GDRAM2WRAM);
}

static void load_i(int buf, int p_t, int ci_t) {
  int by = (p_t / nx) * tp, bx = (p_t % nx) * tp;
  for (int y = 0; y < iw; y++)                 // 一块输入逐行搬，每行 iw 段
    __memcpy_2d_async(&nin[buf * iblk + IDX_I(y, 0, 0)], (long)tci * ELEM,
                      &ifm[by + y][bx][ci_t * tci], (long)CI * ELEM, (long)tci * ELEM, iw,
                      GDRAM2NRAM);
}

// 输出块的搬运：dir 为 GDRAM2ORAM 时把算过一半的部分和搬回片上，反过来就是写回。
static void move_o(int buf, int co_t, int p_t, Dir dir) {
  int by = (p_t / nx) * tp, bx = (p_t % nx) * tp;
  for (int y = 0; y < tp; y++) {
    int32_t *on = &nout[buf * oblk + y * tp * tco];
    int32_t *off = &ofm[by + y][bx][co_t * tco];
    if (dir == GDRAM2ORAM)
      __memcpy_2d_async(on, (long)tco * ELEM, off, (long)CO * ELEM, (long)tco * ELEM, tp, dir);
    else
      __memcpy_2d_async(off, (long)CO * ELEM, on, (long)tco * ELEM, (long)tco * ELEM, tp, dir);
  }
}

static void stage(int j) {                     // 把第 j 块要用的三块数据搬进各自的另一个缓冲区
  Blk *b = &seq[j];
  int id = b->co_t * nci + b->ci_t;
  if (id != last_w) load_w(wcur ^= 1, b->co_t, b->ci_t), last_w = id;
  b->wb = wcur;
  id = b->ci_t * np + b->p_t;
  if (id != last_i) load_i(icur ^= 1, b->p_t, b->ci_t), last_i = id;
  b->ib = icur;
  id = b->co_t * np + b->p_t;
  if (id != last_o) {
    ocur ^= 1;
    b->fresh = !visited[b->co_t][b->p_t];
    if (!b->fresh) move_o(ocur, b->co_t, b->p_t, GDRAM2ORAM);   // 部分和先搬回片上
    visited[b->co_t][b->p_t] = 1;
    last_o = id;
  }
  b->ob = ocur;
}

static void compute(int j) {
  Blk *b = &seq[j];
  const int32_t *wt = &nwt[b->wb * wblk], *in = &nin[b->ib * iblk];
  int32_t *out = &nout[b->ob * oblk];
  int nt = tci / N * KH * KW;
  __wload(&wt[IDX_W(0, 0, 0, 0)], KH * KW * tci, tco);     // 第一条权重，阵列要等它移完
  for (int t = 0; t < nt; t++) {
    if (t + 1 < nt) {                          // 下一条的权重移入另一组寄存器，与本条重叠
      int c2 = (t + 1) / (KH * KW) * N, k2 = (t + 1) % (KH * KW);
      __wload_async(&wt[IDX_W(0, k2 / KW, k2 % KW, c2)], KH * KW * tci, tco);
    }
    int cis = t / (KH * KW) * N, k = t % (KH * KW);
    __mma(out, &in[IDX_I(k / KW, k % KW, cis)], tp, tp, iw * tci, tci, tco,
          !(b->fresh && t == 0));
    if (t + 1 < nt) __wswitch();
  }
}

static void conv(void *args) {
  (void)args;
  stage(0);
  __sync_io();
  for (int j = 0; j < nseq; j++) {
    if (j + 1 < nseq) stage(j + 1);
    compute(j);
    __sync_io();
    if (j + 1 == nseq || seq[j + 1].co_t != seq[j].co_t || seq[j + 1].p_t != seq[j].p_t)
      move_o(seq[j].ob, seq[j].co_t, seq[j].p_t, ORAM2GDRAM);   // 这一块算完了才写回
  }
}

void run(int argc, char **argv) {
  if (argc > 1) memcpy(order, argv[1], 3);
  if (argc > 2) tco = atoi(argv[2]);
  if (argc > 3) tp = atoi(argv[3]);
  if (argc > 4) tci = atoi(argv[4]);
  nco = CO / tco, nx = WO / tp, np = (HO / tp) * nx, nci = CI / tci;
  iw = tp + KW - 1;
  iblk = iw * iw * tci, wblk = tco * KH * KW * tci, oblk = tp * tp * tco;
  if (tco > N || CO % tco || WO % tp || tci % N || CI % tci) {
    printf("配置不合法\n");
    exit(2);
  }
  if (2 * iblk * ELEM > NRAM_SIZE || 2 * wblk * ELEM > WRAM_SIZE || 2 * oblk * ELEM > ORAM_SIZE) {
    printf("便笺装不下：输入 %d、权重 %d、输出 %d 字节各要两份\n", iblk * ELEM, wblk * ELEM,
           oblk * ELEM);
    exit(3);                                   // 调优器据此跳过这个配置
  }
  int d[3], n[3] = { nco, np, nci }, k[3] = { 0, 0, 0 };
  for (int i = 0; i < 3; i++) d[i] = order[i] == 'c' ? 0 : order[i] == 'p' ? 1 : 2;
  for (k[d[0]] = 0; k[d[0]] < n[d[0]]; k[d[0]]++)        // 按给定的次序列出全部分块
    for (k[d[1]] = 0; k[d[1]] < n[d[1]]; k[d[1]]++)
      for (k[d[2]] = 0; k[d[2]] < n[d[2]]; k[d[2]]++) {
        if (nseq == NSEQ) { printf("分块太多\n"); exit(2); }
        seq[nseq++] = (Blk){ k[0], k[1], k[2], 0, 0, 0, 0 };
      }
  wcur = icur = ocur = 1;
  Queue *q = queue_create();
  launch(conv, (Dim){ .tasks = 1, .cores = 1 }, NULL, q);
  queue_sync(q);
}

void report(void) {
  printf("p4-%s-%d-%d-%d", order, tco, tp, tci);
  common();
  printf(" kernel=%ld spad=%d/%d/%d blocks=%d moves=%ld dma=%ld mac=%ld util=%.3f\n",
         launch_cycles(), iblk * ELEM, wblk * ELEM, oblk * ELEM, nseq, st.insts[C_DMA],
         st.cyc[C_DMA], core_busy(0), (double)st.macs / (double)launch_cycles() / (N * N));
}
