/* 一个宽度为 1 的深网络：每一层都是同一个神经元，于是“逐层推理”就是一个递归。
   同一个数学函数有两种写法，一种先递归到底再算本层，一种先算本层再往下递归，
   两者算出来的东西一样，栈上的样子完全不同。 */
#include "rec.h"

long bottom_down, bottom_up;   // 递归到最深一层时栈指针落在哪里

/* 把当前的栈指针取出来。约束 "=r" 让编译器挑一个寄存器接住结果，
   内联汇编的写法在后面一步细说。 */
static long sp_now(void) {
  long r;
  __asm__ volatile("movq %%rsp, %0" : "=r"(r));
  return r;
}

/* 一个神经元：乘权重、回到 Q8、加偏置，再做一次带上限的 ReLU。
   上限是定点推理里常见的饱和，这里还顺便保证了层数很大时不会溢出。 */
int cell(int v) {
  int t = (RW * v >> SHIFT) + RB;
  if (t > RCAP) t = RCAP;
  return t > 0 ? t : 0;
}

/* 先递归到底，回来的路上再算本层。递归调用不是最后一步，每一层都得留着自己的栈帧。 */
int deep_down(int v, int n) {
  if (n == 0) {
    bottom_down = sp_now();
    return v;
  }
  return cell(deep_down(v, n - 1));
}

/* 先算本层再往下递归，递归调用是本函数要做的最后一件事，也就是一次尾调用。 */
int deep_up(int v, int n) {
  if (n == 0) {
    bottom_up = sp_now();
    return v;
  }
  return deep_up(cell(v), n - 1);
}

/* 一个叶子函数：它不再调用别人，局部数组只有 32 字节，放得进红区。 */
int leaf_pick(const int *x, int k) {
  int t[IN];
  for (int j = 0; j < IN; j++) t[j] = (RW * x[j] >> SHIFT) + RB;
  return t[k & (IN - 1)];            // 下标到运行时才知道，数组只能待在内存里
}
