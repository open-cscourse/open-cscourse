/* 第 0 步：串行基准，以及编译器自己能把这个循环向量化到什么程度。
   同一份源码用四组选项各编一次，见 test.py：-O2、-O3、-O3 -march=native，
   以及再加上 -ffast-math 的一版。编译时用 -fopt-info-vec 看它报告向量化了哪些循环。*/
#include "vec.h"

/* 整个小节要加速的就是这一个循环：对每个样本求一次级数的值，再把 NS 个值加起来。
   s += 这一笔让各次迭代不再互相独立，它决定了编译器敢不敢重排加法的次序。*/
double integrate(const double *a, long n) {
  double s = 0;
  for (long i = 0; i < n; i++) s += horner(a[i]);
  return s;
}

int main(void) {
  pin(0);
  double *a = samples(), best = 1e9, s = 0;
  for (int r = 0; r < ROUNDS; r++) {
    double t = now();
    s = integrate(a, NS);
    t = now() - t;
    if (t < best) best = t;
  }
  s *= STEP;
  printf("mode=serial wall=%.5f val=%.14f err=%.3e ns_per=%.3f\n",
         best, s, s - LI2_HALF, best * 1e9 / (double)NS);
  free(a);
  return 0;
}
