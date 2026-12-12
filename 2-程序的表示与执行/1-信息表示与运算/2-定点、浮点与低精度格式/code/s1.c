/* 第 1 步：浮点为什么长这个样子。把同一个数的三段拆开逐段核对，
   再量一量相邻两个浮点数的间距怎样随指数变化。 */
#include "bits.h"
#include "sum.h"
#include <math.h>
#include <stdio.h>

#define N 10000000

/* 把一个单精度数按 IEEE 754 第 3.4 节的公式自己算一遍，用来核对硬件给的值 */
static double rebuild(float x) {
  uint32_t u = f32_bits(x);
  int S = (int)(u >> 31), E = (int)((u >> 23) & 0xff);
  uint32_t T = u & 0x7fffff;
  double m = (E == 0 ? 0.0 : 1.0) + ldexp((double)T, -23);
  int e = (E == 0 ? 1 : E) - 127;
  return (S ? -1.0 : 1.0) * ldexp(m, e);
}

int main(void) {
  static const float xs[] = {1.0f / 3.0f, 16.695311f, 1e-7f, 65536.0f};
  for (unsigned k = 0; k < sizeof xs / sizeof xs[0]; k++) {
    char buf[44];
    float x = xs[k];
    f32_fields(x, buf);
    uint32_t u = f32_bits(x);
    printf("x=%.9g bits=%s E=%u e=%d T=%u back=%.9g\n",
           (double)x, buf, (u >> 23) & 0xff, (int)((u >> 23) & 0xff) - 127,
           u & 0x7fffff, rebuild(x));
  }

  /* 相邻两个浮点数的间距：定点数处处相同，浮点数每跨过一个 2 的幂就翻一番 */
  static const float ps[] = {1e-7f, 1.0f / 3.0f, 1.0f, 16.695311f, 65536.0f, 1e8f};
  for (unsigned k = 0; k < sizeof ps / sizeof ps[0]; k++)
    printf("gap at %.6g = %.6g\n", (double)ps[k], (double)(nextafterf(ps[k], 1e30f) - ps[k]));

  /* 同一个累加改用单精度浮点：范围绰绰有余，但部分和一大，后面的项就加不进去了 */
  static float a[N];
  harm_fill(a, N);
  printf("stall=%ld naive=%.6f exact=%.6f\n",
         harm_stall(N), (double)sum_naive(a, N), sum_exact(a, N));
  return 0;
}
