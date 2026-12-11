// 第 1 步：同一份核函数跑在几个核上。主机给出任务规模与占用的核数，核函数按 taskId 与
// taskDim 取出自己那一份活。用法为 ./p1 <任务规模> [核数] [划分方式 c 或 p]。
#include <stdlib.h>
#include "kernel.h"
#include "runtime.h"

enum { TCO = N, TP = 14, TCI = CI };
enum { NCO = CO / TCO, NX = WO / TP, NP = (HO / TP) * NX, IW = TP + KW - 1 };
enum { IBLK = IW * IW * TCI, WBLK = TCO * KH * KW * TCI, OBLK = TP * TP * TCO };

static int32_t nin[IBLK], nwt[WBLK], nout[OBLK];

#define IDX_I(y, x, ci) (((y) * IW + (x)) * TCI + (ci))
#define IDX_W(co, ky, kx, ci) ((((co) * KH + (ky)) * KW + (kx)) * TCI + (ci))

typedef struct { char how; } Args;             // 划分方式：c 按输出通道，p 按输出位置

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

// 核函数：与第 0 步的那个只差一行。划分方式决定哪一个维度被切开，taskDim 份里的第 taskId
// 份是自己的活。任务规模取 1 时这一行永远不跳过，整个核函数就退回第 0 步。
static void conv(void *args) {
  char how = ((Args *)args)->how;
  int last_w = -1, last_i = -1;
  for (int co_t = 0; co_t < NCO; co_t++)
    for (int p_t = 0; p_t < NP; p_t++) {
      if ((how == 'c' ? co_t : p_t) % taskDim != taskId) continue;    // 不是自己那一份就跳过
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
  int keys = args.how == 'c' ? NCO : NP;       // 被切开的那个维度有几块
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
  printf("p1-%d%c-%dcore", tasks, args.how, cores);
  common();
  printf(" kernel=%ld moves=%ld dma=%ld mac=%ld peak=%d util=%.3f\n", launch_cycles(),
         st.insts[C_DMA], st.cyc[C_DMA], slow, cores * N * N,
         (double)st.macs / (double)launch_cycles() / (cores * N * N));
}
