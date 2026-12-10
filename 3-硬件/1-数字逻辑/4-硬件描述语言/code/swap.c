// 用 C 描述同样的两个寄存器，对应 swap_nb.v 和 swap_blk.v。
// step_nb 的两段结构与 3.2.1 的模拟器相同，先用旧值算出所有新值，再一起更新。
#include <stdint.h>
#include <stdio.h>

uint8_t a, b;                      // 两个 8 位寄存器

void step_nb(void) {
  uint8_t next_a = b, next_b = a;  // 先算新值，右边用的都是时钟沿之前的旧值
  a = next_a;                      // 时钟沿到来时再一起改写
  b = next_b;
}

void step_blk(void) {
  a = b;                           // 直接赋值，立刻生效
  b = a;                           // 读到的是已经改过的 a
}

int main(void) {
  a = 3; b = 5;                    // 加载 3 和 5，对应 tb_swap.v 里 load 为 1 的那个周期
  for (int i = 0; i < 4; i++) { if (i) step_nb(); printf("nb  %d %d\n", a, b); }
  a = 3; b = 5;
  for (int i = 0; i < 4; i++) { if (i) step_blk(); printf("blk %d %d\n", a, b); }
  return 0;
}
