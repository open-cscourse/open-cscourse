/* 四个只有一行的函数，用来看编译器怎样利用“有符号溢出是未定义行为”这件事。 */
#include <limits.h>
#include "ovf.h"

/* 有符号加法溢出是未定义行为，所以编译器可以认定 x + 1 一定大于 x。 */
int plus1_greater(int x) {
  return x + 1 > x;
}

/* 无符号加法按 2^N 取模回绕是良定义的，所以这一个必须老老实实算。 */
int uplus1_greater(unsigned x) {
  return x + 1 > x;
}

/* 一个常见但错误的溢出判断，它自己就得先把 a + b 算出来。 */
int bad_overflow_check(int a, int b) {
  return a + b < a;
}

/* 正确的写法在相加之前判断，任何一步都不会越界。 */
int good_overflow_check(int a, int b) {
  return (b > 0 && a > INT_MAX - b) || (b < 0 && a < INT_MIN - b);
}

/* 从 start 起反复乘 2，数到它不再为正为止。乘法一旦溢出，这个循环会不会停
   就取决于编译器怎样对待那次未定义行为。 */
int pow2_steps(int start) {
  int c = 0;
  for (int i = start; i > 0; i *= 2) c++;
  return c;
}
