/* 第 2 步：用 OpenMP 把同一个循环分给几条线程。编译：cc -O2 -fopenmp。
   本步不开向量化（不加 -march=native，也不写内建函数），测出来的就是线程这一维。
   用法：v2 par | v2 scope | v2 sched。每一轮里串行基准与各并行版本交错着测。*/
#include "vec.h"
#include <omp.h>

static double *a;

static double sum_serial(void) {                 /* 串行基准，与第 0 步的循环逐字相同 */
  double s = 0;
  for (long i = 0; i < NS; i++) s += horner(a[i]);
  return s;
}

/* 一行指示符：循环的迭代由运行时分给线程组，部分和用归约子句合并 */
static double sum_omp(int nt) {
  double s = 0;
#pragma omp parallel for num_threads(nt) reduction(+ : s)
  for (long i = 0; i < NS; i++) s += horner(a[i]);
  return s;
}

/* 忘记写归约子句的版本：s 在并行区之外声明，按默认规则是共享的，
   几条线程同时对它做读改写，丢掉的那些更新再也找不回来 */
static double sum_race(int nt) {
  double s = 0;
#pragma omp parallel for num_threads(nt)
  for (long i = 0; i < NS; i++) s += horner(a[i]);
  return s;
}

/* 中间变量也忘了声明私有：按规范 x 和 v 同样是共享的，这个程序是错的，
   但编译器把它们放在寄存器里，几条线程并没有真的互相覆盖 */
static double sum_shared(int nt) {
  double s = 0, x, v;
#pragma omp parallel for num_threads(nt) reduction(+ : s)
  for (long i = 0; i < NS; i++) {
    x = a[i];
    v = horner(x);
    s += v;
  }
  return s;
}

/* 自己开一个部分和数组代替归约子句：各线程只在最后写一次自己那一格 */
static double sum_array(int nt) {
  static double part[64];
  memset(part, 0, sizeof part);
#pragma omp parallel num_threads(nt)
  {
    int t = omp_get_thread_num(), n = omp_get_num_threads();
    double p = 0;
    for (long i = t; i < NS; i += n) p += horner(a[i]);
    part[t] = p;
  }
  double s = 0;
  for (int t = 0; t < nt; t++) s += part[t];
  return s;
}

/* 每次迭代都往共享数组里累加一次，相邻两格落在同一个缓存行里 */
static double sum_false(int nt) {
  static double part[64];
  memset(part, 0, sizeof part);
#pragma omp parallel num_threads(nt)
  {
    int t = omp_get_thread_num(), n = omp_get_num_threads();
    for (long i = t; i < NS; i += n) part[t] += horner(a[i]);
  }
  double s = 0;
  for (int t = 0; t < nt; t++) s += part[t];
  return s;
}

/* 负载不均的循环：把样本切成 NCH 块，第 j 块的长度正比于 j + 1，
   最后一块的工作量是第一块的 NCH 倍，而各块加起来仍是同一个积分。*/
#define NCH 64
static inline long bound(int j) {
  return (long)((double)NS * (double)j * (double)(j + 1) / ((double)NCH * (NCH + 1)));
}

static double sum_sched(int nt, omp_sched_t kind) {
  double s = 0;
  omp_set_schedule(kind, 0);                     /* schedule(runtime) 到运行时才取调度方式 */
#pragma omp parallel for num_threads(nt) reduction(+ : s) schedule(runtime)
  for (int j = 0; j < NCH; j++) {
    double p = 0;
    for (long i = bound(j); i < bound(j + 1); i++) p += horner(a[i]);
    s += p;
  }
  return s;
}

#define MAXC 10
static double best[MAXC], val[MAXC];
static const char *tag[MAXC];

static void take(int m, const char *name, double t0, double v) {
  double t = now() - t0;
  tag[m] = name;
  if (t < best[m]) best[m] = t, val[m] = v;
}

int main(int argc, char **argv) {
  const char *what = argc > 1 ? argv[1] : "par";
  int nc = 0;
  a = samples();
  for (int m = 0; m < MAXC; m++) best[m] = 1e9;

  for (int r = 0; r < ROUNDS; r++) {
    double t = now();
    take(0, "serial", t, sum_serial());
    if (strcmp(what, "par") == 0) {
      nc = 5;
      for (int p = 1; p <= 4; p++) { t = now(); take(p, "p", t, sum_omp(p)); }
    } else if (strcmp(what, "scope") == 0) {
      nc = 4;
      t = now(); take(1, "reduction", t, sum_omp(2));
      t = now(); take(2, "array", t, sum_array(2));
      t = now(); take(3, "false", t, sum_false(2));
      printf("run=%d race=%.14f shared=%.14f\n", r, sum_race(2) * STEP, sum_shared(2) * STEP);
    } else {
      nc = 7;
      omp_sched_t kd[3] = { omp_sched_static, omp_sched_dynamic, omp_sched_guided };
      const char *nm[3] = { "static", "dynamic", "guided" };
      for (int p = 2, m = 1; p <= 4; p += 2)
        for (int i = 0; i < 3; i++, m++) { t = now(); take(m, nm[i], t, sum_sched(p, kd[i])); }
    }
  }

  printf("mode=serial wall=%.5f val=%.14f\n", best[0], val[0] * STEP);
  for (int m = 1; m < nc; m++) {
    if (strcmp(what, "par") == 0)
      printf("p=%d wall=%.5f speedup=%.3f eff=%.3f val=%.14f\n",
             m, best[m], best[0] / best[m], best[0] / best[m] / m, val[m] * STEP);
    else if (strcmp(what, "sched") == 0)
      printf("p=%d sched=%s wall=%.5f speedup=%.3f val=%.14f\n",
             m <= 3 ? 2 : 4, tag[m], best[m], best[0] / best[m], val[m] * STEP);
    else
      printf("acc=%s wall=%.5f speedup=%.3f val=%.14f\n",
             tag[m], best[m], best[0] / best[m], val[m] * STEP);
  }
  free(a);
  return 0;
}
