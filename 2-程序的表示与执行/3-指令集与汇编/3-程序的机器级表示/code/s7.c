/* 第 7 步：C 与汇编互相调用，以及内联汇编。手写的隐藏层与 C 版本逐位相同；
   内联汇编把寄存器分配的那份合同交到了程序员手上，破坏列表写错就要出事。 */
#include <stdio.h>
#include "nn.h"
#include "save.h"
#include "trace.h"

void layer1_asm(const int w[HID][IN], const int b[HID], const int x[IN], int y[HID]);

/* 两个 Q8 相乘再回到 Q8。"+r" 说明这个操作数既是输入又是输出，
   %0 与 %1 按出现次序指代两个操作数，"cc" 告诉编译器标志位被动过了。 */
static int q8mul(int a, int b) {
  __asm__("imull %1, %0\n\tsarl $8, %0" : "+r"(a) : "r"(b) : "cc");
  return a;
}

/* 下面两个函数的汇编一模一样，都把 %rbx 当草稿纸用，区别只在有没有把它写进破坏列表。
   写了，编译器就会在序言里替调用者把 %rbx 存起来；没写，它以为这里什么也没发生。 */
int asm_declared(int v) {
  __asm__ volatile("movl $0, %%ebx" ::: "rbx");
  return v > 0 ? v : 0;
}

int asm_undeclared(int v) {
  __asm__ volatile("movl $0, %%ebx" : : :);
  return v > 0 ? v : 0;
}

int main(void) {
  int ref[HID], got[HID];
  trace_begin((const void *)layer1, 256);
  layer1(w1, b1, x0, ref);
  long nc = trace_end();
  trace_begin((const void *)layer1_asm, 256);
  layer1_asm(w1, b1, x0, got);
  long na = trace_end();
  int same = 1;
  for (int i = 0; i < HID; i++) same = same && ref[i] == got[i];
  printf("same=%d h=%d,%d,%d,%d insns c=%ld asm=%ld\n",
         same, got[0], got[1], got[2], got[3], nc, na);

  /* 内联汇编算出来的要和 C 的表达式一样 */
  int ok = 1;
  for (int j = 0; j < IN; j++)
    ok = ok && q8mul(w1[0][j], x0[j]) == (w1[0][j] * x0[j] >> SHIFT);
  printf("q8mul_ok=%d q8mul=%d\n", ok, q8mul(w1[0][0], x0[0]));

  printf("declared=%#lx undeclared=%#lx\n",
         probe_rbx(asm_declared), probe_rbx(asm_undeclared));
  return 0;
}
