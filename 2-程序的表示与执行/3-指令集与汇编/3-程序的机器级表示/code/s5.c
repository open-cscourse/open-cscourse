/* 第 5 步：栈帧。让递归的每一层自己报出栈指针落在哪里，相邻两层之差就是一层栈帧。 */
#include <stdio.h>
#include <sys/resource.h>
#include "rec.h"
#include "trace.h"

int main(void) {
  /* 递归 n 层，最深那一层报出来的栈指针与 n 成线性关系，斜率就是一层栈帧的字节数 */
  long d0, d1, d8;
  deep_down(x0[0], 0);
  d0 = bottom_down;
  deep_down(x0[0], 1);
  d1 = bottom_down;
  deep_down(x0[0], 8);
  d8 = bottom_down;
  printf("down frame=%ld frame8=%ld\n", d0 - d1, (d0 - d8) / 8);

  long u0, u1, u8;
  deep_up(x0[0], 0);
  u0 = bottom_up;
  deep_up(x0[0], 1);
  u1 = bottom_up;
  deep_up(x0[0], 8);
  u8 = bottom_up;
  printf("up frame=%ld frame8=%ld\n", u0 - u1, (u0 - u8) / 8);

  /* 两种写法算的是同一个函数，逐位相同 */
  int same = 1, v = 0;
  for (int n = 0; n <= 12; n++) {
    v = deep_down(x0[0], n);
    same = same && v == deep_up(x0[0], n);
  }
  printf("same=%d v12=%d\n", same, v);

  /* 叶子函数不必调整栈指针，局部数组就放在栈指针下面那 128 字节的红区里 */
  printf("leaf=%d\n", leaf_pick(x0, 5));

  struct rlimit rl;
  getrlimit(RLIMIT_STACK, &rl);
  printf("stack_limit=%ld max_depth=%ld\n",
         (long)rl.rlim_cur, (long)rl.rlim_cur / (d0 - d1));

  /* 整个网络的 forward：隐藏层那个数组取了地址，只能放在它的栈帧上 */
  int y[OUT];
  trace_begin((const void *)forward, 128);
  forward(x0, y);
  printf("forward_insns=%ld y=%d,%d\n", trace_end(), y[0], y[1]);
  return 0;
}
