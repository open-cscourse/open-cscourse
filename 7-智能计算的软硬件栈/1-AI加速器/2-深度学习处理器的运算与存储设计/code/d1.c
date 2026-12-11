// 第 1 步：向量乘加单元的周期级模型。16 个乘法器与一棵四级加法树组成一条流水线，
// 每拍可以接收一条指令，但结果要 6 拍之后才回到累加器。用法为 ./d1 [累加器个数]，
// 它决定一轮里有多少个互相独立的乘加可以交错发出。操作数都假定已经在片上。
#include <stdlib.h>
#include "dlp.h"

enum { N = 16, MUL = 1, TREE = 4, ADD = 1 };   // 乘法、加法树、累加各占的流水级数
enum { LAT = MUL + TREE + ADD, UMAX = 16 };    // 一条向量乘加指令从发出到结果可用的拍数

static int U = 1;                              // 轮转使用的累加器个数
static int32_t acc[UMAX];                      // 累加器，对应阵列底部的部分和寄存器
static long issue, ready[UMAX], stall;         // 上一条指令发出的那一拍；各累加器可用的那一拍

// 向量乘加指令：16 个乘法器算出 16 个乘积，加法树把它们归约成一个数，再累加到 acc[u] 上。
// 单元每拍能接收一条指令，但 acc[u] 要等上一条写它的指令走完 6 级流水才读得到。
static void vmac(int u, const int32_t *a, const int32_t *b) {
  long t = issue + 1;
  if (ready[u] > t) {
    stall += ready[u] - t;                     // 等归约结果回到累加器，这些拍单元空转
    t = ready[u];
  }
  issue = t;
  ready[u] = t + LAT;
  st.insts[C_MAC]++;
  st.macs += N;
  for (int i = 0; i < N; i++) acc[u] += a[i] * b[i];
}

void run(int argc, char **argv) {
  if (argc > 1) U = atoi(argv[1]);
  if (U < 1 || U > UMAX || CO % U != 0) {
    printf("累加器个数要在 1 到 %d 之间，并且能整除输出通道数 %d\n", UMAX, CO);
    exit(2);
  }
  for (int co0 = 0; co0 < CO; co0 += U)        // 一轮算 U 个输出通道上的同一个输出位置
    for (int yo = 0; yo < HO; yo++)
      for (int xo = 0; xo < WO; xo++) {
        for (int u = 0; u < U; u++) acc[u] = 0;
        for (int ky = 0; ky < KH; ky++)
          for (int kx = 0; kx < KW; kx++)
            for (int ci = 0; ci < CI; ci += N)
              for (int u = 0; u < U; u++)       // 轮流发给 U 个累加器，相邻两条互不依赖
                vmac(u, &ifm[yo + ky][xo + kx][ci], &wgt[co0 + u][ky][kx][ci]);
        for (int u = 0; u < U; u++) ofm[yo][xo][co0 + u] = acc[u];
      }
  st.cyc[C_MAC] = issue + LAT;                 // 最后一条指令的结果流出流水线才算做完
}

void report(void) {
  printf("d1-%d macs=%ld cycles=%ld mac/cyc=%.2f peak=%d util=%.3f lat=%d stall=%ld\n",
         U, st.macs, cycles(), (double)st.macs / (double)cycles(), N,
         (double)st.macs / (double)cycles() / N, LAT, stall);
}
