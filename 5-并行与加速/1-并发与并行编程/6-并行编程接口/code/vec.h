/* 本小节各步共用的部分：被加速的那个计算、计时、绑核，以及多轮取最好的一轮。
   四种接口算的都是同一个积分，所以各步的结果可以逐位比较。
   编译见 test.py，各步的源文件是 v0.c 到 v4.c 与 v5.go。*/
#ifndef VEC_H
#define VEC_H
#ifndef _GNU_SOURCE
#define _GNU_SOURCE
#endif
#include <math.h>
#include <sched.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#define LGN 22                                 /* 样本数取 2 的 22 次方，数组 32 MiB */
#define NS (1L << LGN)
#define TERMS 16                               /* 级数截断到 16 项，截断误差约 1e-7 */
#define ROUNDS 7                               /* 每种配置测这么多轮，取最快的一轮 */
#define LI2_HALF 0.5822405264650125            /* pi^2/12 - (ln 2)^2/2，积分的准确值 */

static inline double now(void) {               /* 墙上时间，单位是秒 */
  struct timespec t;
  clock_gettime(CLOCK_MONOTONIC, &t);
  return (double)t.tv_sec + 1e-9 * (double)t.tv_nsec;
}

static inline void pin(int cpu) {              /* 把当前线程绑在第 cpu 号逻辑处理器上 */
  cpu_set_t s;
  CPU_ZERO(&s);
  CPU_SET(cpu, &s);
  sched_setaffinity(0, sizeof s, &s);
}

/* 被加速的那个按元素的函数：把 -ln(1-x)/x 的幂级数截断到 TERMS 项，用秦九韶法求值。
   x 在 [0, 0.5) 内，所以级数收敛得很快，16 项之后的尾巴不到 1e-7。
   一次调用是 TERMS-1 次乘加，除此之外不访存，循环因此是算术受限的。*/
static inline double horner(double x) {
  double v = 1.0 / TERMS;
  for (int k = TERMS - 1; k >= 1; k--) v = v * x + 1.0 / k;
  return v;
}

/* 把 [0, 0.5) 等分成 NS 份，取每一份的中点作样本。各步都读同一个数组。*/
static inline double *samples(void) {
  double *a = aligned_alloc(64, (size_t)NS * sizeof(double) + 64);
  double h = 0.5 / (double)NS;
  if (!a) exit(2);
  for (long i = 0; i < NS; i++) a[i] = ((double)i + 0.5) * h;
  return a;
}

#define STEP (0.5 / (double)NS)                /* 中点法则的步长 */

#endif
