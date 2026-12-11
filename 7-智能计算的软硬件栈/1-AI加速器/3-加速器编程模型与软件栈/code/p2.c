// 第 2 步：三块便笺写进程序。地址空间限定符说明每个数组在哪一块便笺上，容量够不够由
// 编译期的断言检查。分块大小可以在编译时换：cc -DTP=7 ... 用法与第 1 步相同。
#include <stdlib.h>
#include "kernel.h"
#include "runtime.h"

#ifndef TP
#define TP 14                                  // 输出位置块的边长，要能整除 28
#endif
enum { TCO = N, TCI = CI };
enum { NCO = CO / TCO, NX = WO / TP, NP = (HO / TP) * NX, IW = TP + KW - 1 };
enum { IBLK = IW * IW * TCI, WBLK = TCO * KH * KW * TCI, OBLK = TP * TP * TCO };

__nram__ int32_t nin[IBLK];                    // 输入便笺上的一块输入，按 [y][x][ci] 存放
__wram__ int32_t nwt[WBLK];                    // 权重便笺上的一块权重，按 [co][ky][kx][ci] 存放
__oram__ int32_t nout[OBLK];                   // 输出便笺上的一块输出，按 [y][x][co] 存放

// 便笺装不下就在编译期报错，而不是运行时算错或者越界。
_Static_assert(sizeof nin <= NRAM_SIZE, "input tile does not fit in NRAM");
_Static_assert(sizeof nwt <= WRAM_SIZE, "weight tile does not fit in WRAM");
_Static_assert(sizeof nout <= ORAM_SIZE, "output tile does not fit in ORAM");

#define IDX_I(y, x, ci) (((y) * IW + (x)) * TCI + (ci))
#define IDX_W(co, ky, kx, ci) ((((co) * KH + (ky)) * KW + (kx)) * TCI + (ci))

typedef struct { char how; } Args;

static void load_w(int co_t) {
  __memcpy(nwt, &wgt[co_t * TCO][0][0][0], (long)WBLK * ELEM, GDRAM2WRAM);
}

static void load_i(int p_t) {
  int by = (p_t / NX) * TP, bx = (p_t % NX) * TP;
  __memcpy_2d(nin, (long)IW * TCI * ELEM, &ifm[by][bx][0], (long)WP * CI * ELEM,
              (long)IW * TCI * ELEM, IW, GDRAM2NRAM);
}

static void store_o(int co_t, int p_t) {
  int by = (p_t / NX) * TP, bx = (p_t % NX) * TP;
  for (int y = 0; y < TP; y++)
    __memcpy_2d_async(&ofm[by + y][bx][co_t * TCO], (long)CO * ELEM, &nout[y * TP * TCO],
                      (long)TCO * ELEM, (long)TCO * ELEM, TP, ORAM2GDRAM);
  __sync_io();
}

static void conv(void *args) {
  char how = ((Args *)args)->how;
  int last_w = -1, last_i = -1;
  for (int co_t = 0; co_t < NCO; co_t++)
    for (int p_t = 0; p_t < NP; p_t++) {
      if ((how == 'c' ? co_t : p_t) % taskDim != taskId) continue;
      if (co_t != last_w) load_w(last_w = co_t);
      if (p_t != last_i) load_i(last_i = p_t);
      for (int cis = 0; cis < TCI; cis += N)
        for (int ky = 0; ky < KH; ky++)
          for (int kx = 0; kx < KW; kx++) {
            __wload(&nwt[IDX_W(0, ky, kx, cis)], KH * KW * TCI, TCO);
            __mma(nout, &nin[IDX_I(ky, kx, cis)], TP, TP, IW * TCI, TCI, TCO,
                  !(cis == 0 && ky == 0 && kx == 0));
          }
      store_o(co_t, p_t);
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
  printf("p2-TP%d-%d%c-%dcore", TP, tasks, args.how, cores);
  common();
  printf(" kernel=%ld spad=%zu/%zu/%zu moves=%ld dma=%ld stream=%d util=%.3f\n", launch_cycles(),
         sizeof nin, sizeof nwt, sizeof nout, st.insts[C_DMA], st.cyc[C_DMA], TP * TP,
         (double)st.macs / (double)launch_cycles() / (cores * N * N));
}
