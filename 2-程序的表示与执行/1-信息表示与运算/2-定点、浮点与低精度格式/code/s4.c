/* 第 4 步：特殊值。阶码的两个保留档位换来了零、无穷、非数和非规格化数，
   它们不是补丁，而是让每一个运算都有定义所必需的。 */
#include "bits.h"
#include <math.h>
#include <pmmintrin.h>
#include <stdio.h>

static void show(const char *name, float x) {
  char buf[44];
  f32_fields(x, buf);
  printf("%-10s %s %-12s %.9g\n", name, buf, f32_kind(x), (double)x);
}

int main(void) {
  show("+0", 0.0f);
  show("-0", -0.0f);
  show("min_sub", f32_from(0x00000001));   /* 最小正非规格化数，阶码全零而尾数为一 */
  show("max_sub", f32_from(0x007fffff));
  show("min_norm", f32_from(0x00800000));  /* 最小正规格化数，正好是最大非规格化数的下一个 */
  show("max_norm", f32_from(0x7f7fffff));
  show("+inf", f32_from(0x7f800000));      /* 阶码全一而尾数全零 */
  show("qNaN", f32_from(0x7fc00000));      /* 阶码全一而尾数首位为一，是安静的非数 */
  show("sNaN", f32_from(0x7fa00000));      /* 尾数首位为零而其余不全为零，是发信号的非数 */

  volatile float z = 0.0f, one = 1.0f, inf = f32_from(0x7f800000);
  printf("1/+0=%.9g 1/-0=%.9g 0/0=%s inf-inf=%s inf*0=%s\n",
         (double)(one / z), (double)(one / -z), f32_kind(z / z),
         f32_kind(inf - inf), f32_kind(inf * z));
  volatile float nan = z / z;
  printf("nan==nan:%d nan!=nan:%d nan<1:%d nan>=1:%d nan+1:%s\n",
         nan == nan, nan != nan, nan < one, nan >= one, f32_kind(nan + one));

  /* 渐进下溢：相邻两个最小规格化数之差只有非规格化数装得下。
     把 x86 的冲零位打开，这个差就变成零，于是出现“两个数不等而相减得零”。 */
  float x = f32_from(0x00800000), y = nextafterf(x, 2.0f);
  printf("ne=%d sub=%.9g kind=%s\n", x != y, (double)(y - x), f32_kind(y - x));
  _MM_SET_FLUSH_ZERO_MODE(_MM_FLUSH_ZERO_ON);
  _MM_SET_DENORMALS_ZERO_MODE(_MM_DENORMALS_ZERO_ON);
  volatile float vx = x, vy = y;
  printf("ftz ne=%d sub=%.9g\n", vx != vy, (double)(vy - vx));
  _MM_SET_FLUSH_ZERO_MODE(_MM_FLUSH_ZERO_OFF);
  _MM_SET_DENORMALS_ZERO_MODE(_MM_DENORMALS_ZERO_OFF);
  return 0;
}
