// 第 5 步：一层不只有卷积。卷积接整流线性激活接 2×2 最大池化，三个算子可以各起一个核函数，
// 也可以融合成一个核函数、把中间结果留在片上。再用两条队列与一个事件把两半的活并起来。
// 用法为 ./p5 <u 不融合 | f 融合 | q 两条队列>。
#include <stdlib.h>
#include "kernel.h"
#include "runtime.h"

enum { TCO = N, TP = 14, TCI = CI };
enum { NCO = CO / TCO, NX = WO / TP, NP = (HO / TP) * NX, IW = TP + KW - 1 };
enum { IBLK = IW * IW * TCI, WBLK = TCO * KH * KW * TCI, OBLK = TP * TP * TCO };
enum { PBLK = TP / 2 * TP / 2 * TCO, NT = TCI / N * KH * KW, NSEQ = NCO * NP };

__nram__ int32_t nin[2][IBLK];
__wram__ int32_t nwt[2][WBLK];
__oram__ int32_t nout[2][OBLK];
__oram__ int32_t npool[2][PBLK];               // 池化之后的一块，只有融合时用到

_Static_assert(sizeof nin <= NRAM_SIZE, "two input tiles do not fit in NRAM");
_Static_assert(sizeof nwt <= WRAM_SIZE, "two weight tiles do not fit in WRAM");
_Static_assert(sizeof nout + sizeof npool <= ORAM_SIZE, "output tiles do not fit in ORAM");

#define IDX_I(y, x, ci) (((y) * IW + (x)) * TCI + (ci))
#define IDX_W(co, ky, kx, ci) ((((co) * KH + (ky)) * KW + (kx)) * TCI + (ci))

typedef struct { int fuse, co_lo, co_hi; } Args;     // 是否融合，以及这次管哪几块输出通道

static int co_of[NSEQ], p_of[NSEQ], wb[NSEQ], ib[NSEQ], ob[NSEQ];
static int nseq, wcur, icur, ocur, last_w, last_i;

static void plan(const Args *a) {
  nseq = 0, wcur = icur = ocur = 1, last_w = last_i = -1;
  for (int co_t = a->co_lo; co_t < a->co_hi; co_t++)
    for (int p_t = 0; p_t < NP; p_t++)
      if (p_t % taskDim == taskId) {
        co_of[nseq] = co_t, p_of[nseq] = p_t;
        nseq++;
      }
}

static void stage(int j) {
  if (co_of[j] != last_w) {
    wcur ^= 1;
    __memcpy_async(nwt[wcur], &wgt[co_of[j] * TCO][0][0][0], (long)WBLK * ELEM, GDRAM2WRAM);
    last_w = co_of[j];
  }
  wb[j] = wcur;
  if (p_of[j] != last_i) {
    icur ^= 1;
    int by = (p_of[j] / NX) * TP, bx = (p_of[j] % NX) * TP;
    __memcpy_2d_async(nin[icur], (long)IW * TCI * ELEM, &ifm[by][bx][0], (long)WP * CI * ELEM,
                      (long)IW * TCI * ELEM, IW, GDRAM2NRAM);
    last_i = p_of[j];
  }
  ib[j] = icur;
  ob[j] = (ocur ^= 1);
}

static void compute(int j) {
  const int32_t *wt = nwt[wb[j]], *in = nin[ib[j]];
  int32_t *out = nout[ob[j]];
  __wload(&wt[IDX_W(0, 0, 0, 0)], KH * KW * TCI, TCO);
  for (int t = 0; t < NT; t++) {
    if (t + 1 < NT) {
      int cis = (t + 1) / (KH * KW) * N, k = (t + 1) % (KH * KW);
      __wload_async(&wt[IDX_W(0, k / KW, k % KW, cis)], KH * KW * TCI, TCO);
    }
    int cis = t / (KH * KW) * N, k = t % (KH * KW);
    __mma(out, &in[IDX_I(k / KW, k % KW, cis)], TP, TP, IW * TCI, TCI, TCO, t != 0);
    if (t + 1 < NT) __wswitch();
  }
}

// 不融合时把整块卷积结果写回片外，融合时就地做激活与池化，只把小了四倍的那一块写回去。
static void drain(int j, int fuse) {
  int by = (p_of[j] / NX) * TP, bx = (p_of[j] % NX) * TP, co = co_of[j] * TCO;
  int32_t *out = nout[ob[j]];
  if (!fuse) {
    for (int y = 0; y < TP; y++)
      __memcpy_2d_async(&ofm[by + y][bx][co], (long)CO * ELEM, &out[y * TP * TCO],
                        (long)TCO * ELEM, (long)TCO * ELEM, TP, ORAM2GDRAM);
    return;
  }
  int32_t *pool = npool[ob[j]];
  __relu(out, out, (long)OBLK);                // 激活就在输出便笺上原地做
  __maxpool(pool, out, TP, TP, TCO);           // 池化的结果小了四倍
  for (int y = 0; y < TP / 2; y++)
    __memcpy_2d_async(&pfm[by / 2 + y][bx / 2][co], (long)CO * ELEM, &pool[y * (TP / 2) * TCO],
                      (long)TCO * ELEM, (long)TCO * ELEM, TP / 2, ORAM2GDRAM);
}

static void conv(void *args) {
  Args *a = args;
  plan(a);
  stage(0);
  __sync_io();
  for (int j = 0; j < nseq; j++) {
    if (j + 1 < nseq) stage(j + 1);
    compute(j);
    __sync_io();
    drain(j, a->fuse);
  }
}

// 激活核函数：一个任务一次处理片外输出特征图的一行，搬进来、算、搬回去。
static void relu_k(void *args) {
  Args *a = args;
  int c0 = a->co_lo * TCO, ch = (a->co_hi - a->co_lo) * TCO;
  int32_t *buf = nin[0];                       // 卷积核函数不在跑，它的便笺可以借来用
  for (int y = taskId; y < HO; y += taskDim) {
    __memcpy_2d(buf, (long)ch * ELEM, &ofm[y][0][c0], (long)CO * ELEM, (long)ch * ELEM, WO,
                GDRAM2NRAM);
    __relu(buf, buf, (long)WO * ch);
    __memcpy_2d(&ofm[y][0][c0], (long)CO * ELEM, buf, (long)ch * ELEM, (long)ch * ELEM, WO,
                ORAM2GDRAM);
  }
}

// 池化核函数：一个任务一次处理输出的一行，它要读入片外输出特征图的两行。
static void pool_k(void *args) {
  Args *a = args;
  int c0 = a->co_lo * TCO, ch = (a->co_hi - a->co_lo) * TCO;
  int32_t *buf = nin[0], *pool = nout[0];
  for (int y = taskId; y < PH; y += taskDim) {
    __memcpy_2d(buf, (long)ch * ELEM, &ofm[2 * y][0][c0], (long)CO * ELEM, (long)ch * ELEM,
                2 * WO, GDRAM2NRAM);
    __maxpool(pool, buf, 2, WO, ch);
    __memcpy_2d(&pfm[y][0][c0], (long)CO * ELEM, pool, (long)ch * ELEM, (long)ch * ELEM, PW,
                ORAM2GDRAM);
  }
}

static char mode = 'f';
static long kernels;

void run(int argc, char **argv) {
  if (argc > 1) mode = argv[1][0];
  check_pool = 1;                              // 这一步比较的是激活与池化之后的结果
  static Args all = { .fuse = 0, .co_lo = 0, .co_hi = NCO };
  static Args fused = { .fuse = 1, .co_lo = 0, .co_hi = NCO };
  static Args half[2] = { { 0, 0, 1 }, { 0, 1, NCO } };
  Queue *q0 = queue_create();
  Dim d4 = { .tasks = 4, .cores = 4 }, d2 = { .tasks = 2, .cores = 2 };
  if (mode == 'f') {                           // 融合：一次启动算完整整一层
    launch(conv, d4, &fused, q0);
    kernels = 1;
  } else if (mode == 'u') {                    // 不融合：三个算子三次启动，中间结果走片外
    launch(conv, d4, &all, q0);
    launch(relu_k, d4, &all, q0);
    launch(pool_k, d4, &all, q0);
    kernels = 3;
  } else if (mode == 'q') {                    // 两条队列各算一半，池化等两半都算完
    Queue *q1 = queue_create();
    launch(conv, d2, &half[0], q0);
    launch(relu_k, d2, &half[0], q0);
    launch(conv, d2, &half[1], q1);
    launch(relu_k, d2, &half[1], q1);
    queue_wait(q0, notifier_place(q1));        // 让 q0 上后面的任务等 q1 走到这里
    launch(pool_k, d4, &all, q0);
    queue_sync(q1);
    kernels = 5;
  } else {
    printf("模式只能是 u、f 或者 q\n");
    exit(2);
  }
  queue_sync(q0);
}

void report(void) {
  long slow = 0;
  for (int b = 0; b < KMAX; b++) slow = core_busy(b) > slow ? core_busy(b) : slow;
  printf("p5-%c", mode);
  common();
  printf(" launches=%ld busy=%ld dma=%ld mac=%ld vec=%ld util=%.3f\n", kernels, slow,
         st.cyc[C_DMA], st.cyc[C_MAC], st.cyc[C_VEC],
         (double)st.macs / (double)cycles() / (KMAX * N * N));
}
