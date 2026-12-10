// 第 0 步：直接算这个卷积层，数清它的乘加次数和必须搬运的字节数。
#include "dlp.h"

void run(int argc, char **argv) {
  (void)argc; (void)argv;
  for (int co = 0; co < CO; co++)
    for (int yo = 0; yo < HO; yo++)
      for (int xo = 0; xo < WO; xo++) {
        int32_t acc = 0;                               // 部分和留在一个寄存器里
        for (int ky = 0; ky < KH; ky++)
          for (int kx = 0; kx < KW; kx++)
            for (int ci = 0; ci < CI; ci++) {
              acc += ifm[yo + ky][xo + kx][ci] * wgt[co][ky][kx][ci];
              st.macs++;                               // 一次乘加
              st.bytes += 2 * ELEM;                    // 它的两个操作数各读一次
            }
        ofm[yo][xo][co] = acc;
        st.bytes += ELEM;                              // 结果写回一次
      }
}

void report(void) {
  // 三个张量各搬运一遍所需的字节数，这是任何一台机器都省不掉的部分
  long least = ((long)HP * WP * CI + (long)KH * KW * CI * CO + (long)HO * WO * CO) * ELEM;
  printf("s0 macs=%ld bytes=%ld intensity=%.3f least=%ld least_intensity=%.1f\n",
         st.macs, st.bytes, (double)st.macs / (double)st.bytes,
         least, (double)st.macs / (double)least);
}
