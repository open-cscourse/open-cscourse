/* 第 3 步：参数怎么传、返回值怎么回。C 与手写汇编互相调用，两边都按同一份规范写，
   对得上就说明这份规范确实是双方共同遵守的。 */
#include <stdio.h>
#include "abi.h"
#include "nn.h"
#include "trace.h"

int nine_out[9];

void nine(int a1, int a2, int a3, int a4, int a5, int a6, int a7, int a8, int a9) {
  nine_out[0] = a1; nine_out[1] = a2; nine_out[2] = a3;
  nine_out[3] = a4; nine_out[4] = a5; nine_out[5] = a6;
  nine_out[6] = a7; nine_out[7] = a8; nine_out[8] = a9;
}

int main(void) {
  call_nine();                      // 由手写汇编按规范把 1 到 9 传进来
  printf("nine=");
  for (int i = 0; i < 9; i++) printf("%d%s", nine_out[i], i == 8 ? "\n" : ",");

  struct pair p = ret_pair();
  struct quad q = ret_quad();
  struct big g = ret_big();
  printf("pair=%d,%d quad=%d,%d,%d,%d big=%d,%d,%d,%d,%d,%d\n",
         p.a, p.b, q.a, q.b, q.c, q.d,
         g.v[0], g.v[1], g.v[2], g.v[3], g.v[4], g.v[5]);
  printf("sizes pair=%zu quad=%zu big=%zu\n", sizeof p, sizeof q, sizeof g);

  /* forward 的参数与返回值都是地址：隐藏层那个数组取了地址，只能放在栈帧上 */
  int y[OUT];
  trace_begin((const void *)forward, 128);
  forward(x0, y);
  long n = trace_end();
  printf("forward_insns=%ld y=%d,%d\n", n, y[0], y[1]);
  return 0;
}
