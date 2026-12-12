/* 第 0 步：把一层神经网络交给编译器，看它把数组下标算成什么，以及每条指令跑了几次。 */
#include <stdio.h>
#include "nn.h"
#include "trace.h"

int main(void) {
  int h[HID], y[OUT];
  /* 行优先存放：w1[i][j] 与 w1[0][0] 相差 i * IN + j 个 int */
  printf("sizeof_w1=%zu sizeof_row=%zu off23=%td\n",
         sizeof w1, sizeof w1[0], &w1[2][3] - &w1[0][0]);
  trace_begin((const void *)layer1, 256);
  layer1(w1, b1, x0, h);
  long n = trace_end();
  forward(x0, y);
  printf("h=%d,%d,%d,%d y=%d,%d\n", h[0], h[1], h[2], h[3], y[0], y[1]);
  printf("layer1_insns=%ld\n", n);
  for (long off = 0; off < 256; off++)
    if (trace_at(off) > 0) printf("+%ld:%ld ", off, trace_at(off));
  printf("\n");
  return 0;
}
