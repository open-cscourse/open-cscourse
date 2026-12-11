// 测试驱动，用法为 ./pN [参数 ...]，各步的参数含义见各自的源文件。
// 它填好三个张量，用这一步的写法算一遍卷积层，打印统计量，最后与参考结果逐元素比较。
#include <stdio.h>
#include <string.h>
#include "dlp.h"

int32_t ifm[HP][WP][CI], wgt[CO][KH][KW][CI], ofm[HO][WO][CO], pfm[PH][PW][CO];
int check_pool;
Stat st;
static int32_t ref[HO][WO][CO], rpool[PH][PW][CO];

// 本小节各步的部件都并行工作，总时间由时间线上最后一个部件停下的那一拍决定。
long cycles(void) {
  if (st.span > 0) return st.span;
  long t = 0;
  for (int i = 0; i < NC; i++) t += st.cyc[i];
  return t;
}

double roofline(int peak) {        // 屋顶线预测的每周期乘加次数
  double bound = (double)st.macs / (double)st.bytes * MEM_BYTES;
  return bound < peak ? bound : peak;
}

void common(void) {
  printf(" macs=%ld cycles=%ld mac/cyc=%.2f bytes=%ld intensity=%.2f",
         st.macs, cycles(), (double)st.macs / (double)cycles(),
         st.bytes, (double)st.macs / (double)st.bytes);
}

// 取值在 −8 到 7 之间的伪随机定点数。数值很小，保证各种循环次序下的累加结果逐位相同。
static uint32_t rnd = 1;
static int32_t small(void) {
  rnd = rnd * 1103515245u + 12345u;
  return (int32_t)(rnd >> 28) - 8;
}

int main(int argc, char **argv) {
  for (int y = PAD; y < HP - PAD; y++)          // 补零的一圈始终保持为 0
    for (int x = PAD; x < WP - PAD; x++)
      for (int c = 0; c < CI; c++) ifm[y][x][c] = small();
  for (int ky = 0; ky < KH; ky++)
    for (int kx = 0; kx < KW; kx++)
      for (int ci = 0; ci < CI; ci++)
        for (int co = 0; co < CO; co++) wgt[co][ky][kx][ci] = small();

  for (int y = 0; y < HO; y++)                  // 卷积的参考结果
    for (int x = 0; x < WO; x++)
      for (int co = 0; co < CO; co++) {
        int32_t acc = 0;
        for (int ky = 0; ky < KH; ky++)
          for (int kx = 0; kx < KW; kx++)
            for (int ci = 0; ci < CI; ci++) acc += ifm[y + ky][x + kx][ci] * wgt[co][ky][kx][ci];
        ref[y][x][co] = acc;
      }
  for (int y = 0; y < PH; y++)                  // 激活与池化之后的参考结果
    for (int x = 0; x < PW; x++)
      for (int co = 0; co < CO; co++) {
        int32_t m = 0;
        for (int dy = 0; dy < 2; dy++)
          for (int dx = 0; dx < 2; dx++) {
            int32_t v = ref[2 * y + dy][2 * x + dx][co];
            if (v > m) m = v;                   // 整流线性激活之后的最大值不小于 0
          }
        rpool[y][x][co] = m;
      }

  run(argc, argv);
  report();
  if (check_pool ? memcmp(rpool, pfm, sizeof rpool) != 0 : memcmp(ref, ofm, sizeof ref) != 0) {
    printf("输出与参考结果不符\n");
    return 1;
  }
  return 0;
}
