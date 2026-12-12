/* 第 5 步：几个常用的位操作技巧，以及它们各自依赖补码的哪一条性质。 */
#include <stdint.h>
#include <stdio.h>

/* 取出最低位的那个 1。-x 在补码下等于 ~x + 1，它把最低位的 1 以下保持原样、
   以上全部取反，所以与原值相与只剩这一位。取负要在无符号类型上做。 */
static uint32_t lowest_one(uint32_t x) {
  return x & (~x + 1u);
}

/* 把最低位的 1 清掉。x - 1 把那一位变成 0、把它下面的 0 全变成 1。 */
static uint32_t clear_lowest(uint32_t x) {
  return x & (x - 1u);
}

/* 只剩一个 1 的数才是 2 的幂，0 要单独挡掉。 */
static int is_pow2(uint32_t x) {
  return x != 0 && clear_lowest(x) == 0;
}

/* 数 1 的个数。循环的次数等于 1 的个数，而不是位宽。 */
static int popcount_loop(uint32_t x) {
  int n = 0;
  for (; x != 0; x = clear_lowest(x)) n++;
  return n;
}

/* 把 32 个位两两、四四、八八地并起来数，五轮就够，与 1 的个数无关。 */
static int popcount_swar(uint32_t x) {
  x = x - ((x >> 1) & 0x55555555u);
  x = (x & 0x33333333u) + ((x >> 2) & 0x33333333u);
  x = (x + (x >> 4)) & 0x0f0f0f0fu;
  return (int)((x * 0x01010101u) >> 24);
}

/* 编译器自带的那一个。它能不能用上硬件指令，取决于编译时假定的目标机型。 */
int popcount_builtin(uint32_t x) {
  return __builtin_popcount(x);
}

int main(void) {
  uint32_t x = 0xe6adb8e4u; /* 第 0 步那四个字节拼成的那个字 */
  printf("x=%08x lowest=%08x cleared=%08x pop=%d swar=%d builtin=%d\n", x, lowest_one(x),
         clear_lowest(x), popcount_loop(x), popcount_swar(x), popcount_builtin(x));

  /* 用掩码取出第 8 到第 11 位这四个位，并对齐到最低位。 */
  printf("field=%x set=%08x clr=%08x\n", (x >> 8) & 0xfu, x | (1u << 4), x & ~(1u << 5));

  /* 两种数法在全部 2^32 个值上是不是处处相同，抽样一千万个来看。 */
  int same = 1, pow2 = 0;
  for (uint32_t i = 0; i < 10000000u; i++) {
    uint32_t v = i * 2654435761u; /* 用一个与 2^32 互素的乘子把取值摊开 */
    if (popcount_loop(v) != popcount_swar(v)) same = 0;
    if (is_pow2(i)) pow2++;
  }
  printf("same=%d pow2_below_1e7=%d\n", same, pow2);
  return 0;
}
