/* 第 2 步：舍入。标准规定每一步运算都先算出无穷精确的结果再按当前方向舍入一次，
   默认方向是向最近、平局取偶。换一个方向，同一个累加就给出不同的答案。 */
#include "bits.h"
#include "sum.h"
#include <fenv.h>
#include <stdio.h>
#include <string.h>

#define N 10000000

static void d64_fields(double x, char *buf) {
  uint64_t u;
  memcpy(&u, &x, 8);
  int k = 0;
  for (int i = 63; i >= 0; i--) {
    buf[k++] = (char)('0' + ((u >> i) & 1));
    if (i == 63 || i == 52) buf[k++] = ' ';
  }
  buf[k] = '\0';
}

int main(void) {
  /* 十进制的 0.1 和 0.2 在二进制里都写不尽，存进去就已经不是原来的数了 */
  static const double ds[] = {0.1, 0.2, 0.3, 0.1 + 0.2};
  static const char *names[] = {"0.1", "0.2", "0.3", "0.1+0.2"};
  for (unsigned k = 0; k < 4; k++) {
    char buf[70];
    d64_fields(ds[k], buf);
    printf("%s = %.20f  %s\n", names[k], ds[k], buf);
  }
  printf("eq=%d diff=%.3e\n", 0.1 + 0.2 == 0.3, 0.1 + 0.2 - 0.3);

  /* 平局取偶：间距已经是 2 的时候，加 1 恰好落在两个可表示值正中间 */
  float big = 16777216.0f;   /* 2 的 24 次方，此处相邻浮点数的间距是 2 */
  printf("tie %.1f+1=%.1f %.1f+1=%.1f %.1f+3=%.1f\n", (double)big, (double)(big + 1.0f),
         (double)(big + 2.0f), (double)(big + 2.0f + 1.0f), (double)big, (double)(big + 3.0f));

  /* 同一个累加换四个舍入方向。标准要求二进制实现提供这四个方向，默认是第一个。 */
  static float a[N];
  harm_fill(a, N);
  static const int modes[] = {FE_TONEAREST, FE_TOWARDZERO, FE_UPWARD, FE_DOWNWARD};
  static const char *mn[] = {"roundTiesToEven", "roundTowardZero",
                             "roundTowardPositive", "roundTowardNegative"};
  for (unsigned k = 0; k < 4; k++) {
    fesetround(modes[k]);
    float s = sum_naive(a, N);
    fesetround(FE_TONEAREST);
    printf("%s sum=%.6f\n", mn[k], (double)s);
  }
  printf("exact=%.6f\n", sum_exact(a, N));
  return 0;
}
