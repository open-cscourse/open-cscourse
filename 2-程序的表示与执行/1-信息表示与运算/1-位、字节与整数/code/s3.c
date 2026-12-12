/* 第 3 步：补码为什么这样定，以及有符号与无符号混在一起时的隐式转换。 */
#include <limits.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include "code.h"
#include "show.h"

/* 用 _Generic 把一个表达式的类型问出来，整数常量的类型由标准的表给定。 */
#define TNAME(x) _Generic((x), \
  int: "int", unsigned int: "unsigned", long: "long", unsigned long: "ulong", \
  default: "other")

/* 本意是“从 i 往后至少还剩两个元素”。n 是 size_t，n - 2 在 n 小于 2 时
   不会变成负数，而是绕成一个巨大的无符号数，于是这个判断永远成立。 */
static int has_two_more(size_t n, size_t i) {
  return i < n - 2;
}

int main(void) {
  /* -1 的补码是全一的位模式，这是补码定义的直接推论。 */
  int32_t m1 = -1;
  uint32_t bits;
  memcpy(&bits, &m1, sizeof bits);
  printf("minus1=%08x as_unsigned=%u\n", bits, bits);

  /* 同一个加法器跑三种编码，看它答对了多少。 */
  const struct coding *all[] = {&sign_magnitude, &ones_complement, &twos_complement};
  for (int k = 0; k < 3; k++) {
    long total, good;
    adder_score(all[k], &total, &good);
    printf("%s total=%ld good=%ld\n", all[k]->name, total, good);
  }

  /* 转换到装不下这个值的有符号类型时，标准说结果由实现定义，GCC 的文档
     承诺按 2^N 取模，于是 200 变成 -56。 */
  printf("trunc200=%d trunc300=%d\n", (int)(int8_t)200, (int)(int8_t)300);
  int8_t narrow = -56;
  int wide = narrow;
  printf("sext=%08x zext=%08x\n", (unsigned)wide, (unsigned)(uint8_t)narrow);

  /* 两个操作数一个有符号一个无符号时，通常算术转换把 int 转成 unsigned，
     -1 于是变成了最大值。 */
  int si = -1;
  unsigned ui = 1;
  /* -Wextra 里的 -Wsign-compare 正是为这一句准备的，这里特意关掉它，
     好让这次隐式转换真的发生一回；下面那个函数里两个操作数都是 size_t，
     没有任何警告可报，坑就是这样留下来的。 */
#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wsign-compare"
  printf("cmp=%d as_unsigned=%u\n", si < ui, (unsigned)si);
#pragma GCC diagnostic pop
  printf("two_more=%d\n", has_two_more(1, 0));

  /* 按标准的那张表，十六进制常量可以落到无符号类型上，十进制常量不会。 */
  printf("hex=%s dec=%s hexval=%u decval=%ld\n", TNAME(0x80000000), TNAME(2147483648),
         (unsigned)(0x80000000), (long)(2147483648));
  printf("int_min=%d\n", INT_MIN);
  return 0;
}
