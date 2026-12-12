/* 第 0 步：用整数表示小数。小数点的位置一刀切地决定了分辨率和范围，
   同一个累加在不同的小数点位置下，要么溢出，要么把后面的项整个舍成零。 */
#include "fx.h"
#include <stdio.h>

#define N 10000000              /* 累加 1/1 到 1/N */

int main(void) {
  double ref = 0.0;
  for (int i = N; i >= 1; i--) ref += 1.0 / i;   /* 双精度参考值，从小加到大最准 */
  printf("ref=%.9f\n", ref);
  /* 0.1 在 Q24.8 里只能写成 26/256，这是定点数固有的误差，与浮点无关 */
  printf("tenth=%d/%d=%.7f\n", fx_from(0.1, 8), 1 << 8, fx_to(fx_from(0.1, 8), 8));

  static const int fs[] = {30, 24, 16};
  for (unsigned k = 0; k < sizeof fs / sizeof fs[0]; k++) {
    fx_t s;
    double got = fx_harmonic(N, fs[k], &s);
    printf("Q%d.%d res=%.3e max=%.6g of=%d zero=%ld sum=%.6f err=%.4f\n",
           31 - fs[k], fs[k], fx_res(fs[k]), fx_max(fs[k]), s.first_of, s.zero,
           got, got - ref);
  }
  return 0;
}
