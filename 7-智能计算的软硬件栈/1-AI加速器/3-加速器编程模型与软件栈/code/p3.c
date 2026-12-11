// 第 3 步：流水由程序写出来。每块便笺给两个缓冲区，搬运换成异步的，算第 j 块的时候把第
// j+1 块搬进另一个缓冲区；阵列的权重也照此办理。用法与第 1 步相同。
#include <stdlib.h>
#include "kernel.h"
#include "runtime.h"

enum { TCO = N, TP = 14, TCI = CI };
enum { NCO = CO / TCO, NX = WO / TP, NP = (HO / TP) * NX, IW = TP + KW - 1 };
enum { IBLK = IW * IW * TCI, WBLK = TCO * KH * KW * TCI, OBLK = TP * TP * TCO };
enum { NT = TCI / N * KH * KW, NSEQ = NCO * NP };    // 一块里的矩阵指令条数；分块的个数

__nram__ int32_t nin[2][IBLK];                 // 三块便笺各开两个缓冲区，一个在算一个在搬
__wram__ int32_t nwt[2][WBLK];
__oram__ int32_t nout[2][OBLK];

_Static_assert(sizeof nin <= NRAM_SIZE, "two input tiles do not fit in NRAM");
_Static_assert(sizeof nwt <= WRAM_SIZE, "two weight tiles do not fit in WRAM");
_Static_assert(sizeof nout <= ORAM_SIZE, "two output tiles do not fit in ORAM");

#define IDX_I(y, x, ci) (((y) * IW + (x)) * TCI + (ci))
#define IDX_W(co, ky, kx, ci) ((((co) * KH + (ky)) * KW + (kx)) * TCI + (ci))

typedef struct { char how; } Args;

static int co_of[NSEQ], p_of[NSEQ], wb[NSEQ], ib[NSEQ], ob[NSEQ];   // 自己那一份活
static int nseq, wcur, icur, ocur, last_w, last_i;

// 把自己那一份活先列成一张表，预取下一块才有得可预取。
static void plan(char how) {
  nseq = 0, wcur = icur = ocur = 1, last_w = last_i = -1;
  for (int co_t = 0; co_t < NCO; co_t++)
    for (int p_t = 0; p_t < NP; p_t++)
      if ((how == 'c' ? co_t : p_t) % taskDim == taskId) {
        co_of[nseq] = co_t, p_of[nseq] = p_t;
        nseq++;
      }
}

// 把第 j 块要用的权重与输入搬进另一个缓冲区。块号没变就还用原来那个，什么也不搬。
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
  ob[j] = (ocur ^= 1);                         // 输入通道整个在一块里，输出块算一遍就完
}

static void drain(int j) {                     // 算完的一块输出异步写回，与下一块的计算重叠
  int by = (p_of[j] / NX) * TP, bx = (p_of[j] % NX) * TP;
  for (int y = 0; y < TP; y++)
    __memcpy_2d_async(&ofm[by + y][bx][co_of[j] * TCO], (long)CO * ELEM,
                      &nout[ob[j]][y * TP * TCO], (long)TCO * ELEM, (long)TCO * ELEM, TP,
                      ORAM2GDRAM);
}

static void tile_w(const int32_t *wt, int t) {       // 第 t 条矩阵指令要用的那一块权重
  int cis = t / (KH * KW) * N, k = t % (KH * KW);
  __wload_async(&wt[IDX_W(0, k / KW, k % KW, cis)], KH * KW * TCI, TCO);
}

static void compute(int j) {
  const int32_t *wt = nwt[wb[j]], *in = nin[ib[j]];
  int32_t *out = nout[ob[j]];
  tile_w(wt, 0);                               // 这一块的第一条权重，阵列要等它移完
  __wswitch();
  for (int t = 0; t < NT; t++) {
    if (t + 1 < NT) tile_w(wt, t + 1);         // 下一条的权重移入另一组寄存器，与本条重叠
    int cis = t / (KH * KW) * N, k = t % (KH * KW);
    __mma(out, &in[IDX_I(k / KW, k % KW, cis)], TP, TP, IW * TCI, TCI, TCO, t != 0);
    if (t + 1 < NT) __wswitch();               // 切到刚移入的那一组
  }
}

// 核函数的主体成了一条两级的软件流水线。同步的位置是关键：它放在计算之后，等的是计算
// 之前就发出的那些搬运，于是搬运的拍数落在计算的拍数里面；放到计算之前就全白费了。
static void conv(void *args) {
  plan(((Args *)args)->how);
  stage(0);
  __sync_io();
  for (int j = 0; j < nseq; j++) {
    if (j + 1 < nseq) stage(j + 1);            // 下一块的搬入
    compute(j);                                // 本块的 18 条矩阵指令
    __sync_io();                               // 等下一块到位，以及上一块的写回腾出缓冲区
    drain(j);                                  // 本块的写回，与下一块的计算重叠
  }
}

static int tasks = 1, cores = 1;
static Args args = { .how = 'p' };

void run(int argc, char **argv) {
  if (argc > 1) tasks = atoi(argv[1]);
  cores = argc > 2 ? atoi(argv[2]) : tasks;
  if (argc > 3) args.how = argv[3][0];
  int keys = args.how == 'c' ? NCO : NP;
  if (keys % tasks != 0 || (args.how != 'c' && args.how != 'p')) {
    printf("任务规模要能整除被切开的维度：按输出通道最多 %d 份，按输出位置最多 %d 份\n", NCO, NP);
    exit(2);
  }
  Queue *q = queue_create();
  launch(conv, (Dim){ .tasks = tasks, .cores = cores }, &args, q);
  queue_sync(q);
}

void report(void) {
  long slow = 0;
  for (int b = 0; b < cores; b++) slow = core_busy(b) > slow ? core_busy(b) : slow;
  printf("p3-%d%c-%dcore", tasks, args.how, cores);
  common();
  printf(" kernel=%ld moves=%ld dma=%ld mac=%ld wload=%ld peak=%d util=%.3f\n", launch_cycles(),
         st.insts[C_DMA], st.cyc[C_DMA], slow, st.cyc[C_MEM], cores * N * N,
         (double)st.macs / (double)launch_cycles() / (cores * N * N));
}
