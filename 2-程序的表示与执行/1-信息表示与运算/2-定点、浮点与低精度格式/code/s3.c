/* 第 3 步：误差怎么积累。同一组数按不同次序相加得到不同的结果，
   把每一步丢掉的那一点记下来再还回去，误差就被补偿掉了。 */
#include "sum.h"
#include <math.h>
#include <stdio.h>

#define N 10000000

static float a[N];

static void show(const char *name, float got, double ref) {
  printf("%s=%.6f rel=%.3e\n", name, (double)got, fabs((double)got - ref) / ref);
}

int main(void) {
  harm_fill(a, N);
  double ref = sum_exact(a, N);
  printf("exact=%.6f\n", ref);
  show("naive", sum_naive(a, N), ref);
  show("reverse", sum_reverse(a, N), ref);
  show("block1024", sum_block(a, N, 1024), ref);
  show("kahan", sum_kahan(a, N), ref);

  /* 换成“向量、矩阵与自定义扩展”一节用过的那组数：一个 1e8 和 1002 个 1。
     单精度在 1e8 附近的间距已经是 8，一个一个地加，1002 个 1 全部丢失。 */
  long m = 1003;
  a[0] = 1e8f;
  for (long i = 1; i < m; i++) a[i] = 1.0f;
  double ref2 = sum_exact(a, m);
  printf("spike exact=%.0f\n", ref2);
  printf("spike naive=%.0f block8=%.0f block256=%.0f kahan=%.0f\n",
         (double)sum_naive(a, m), (double)sum_block(a, m, 8),
         (double)sum_block(a, m, 256), (double)sum_kahan(a, m));
  return 0;
}
