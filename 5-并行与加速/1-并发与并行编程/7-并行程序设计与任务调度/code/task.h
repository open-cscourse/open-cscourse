/* 本小节各步共用的部分：计时、绑定逻辑处理器、被并行化的那个计算，以及任务的表示。
   编译：cc -std=c11 -O2 -pthread -lm，各步的源文件见 t0.c 到 t4.c。*/
#ifndef TASK_H
#define TASK_H
#ifndef _GNU_SOURCE
#define _GNU_SOURCE
#endif
#include <math.h>
#include <pthread.h>
#include <sched.h>
#include <stdatomic.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#define NCELL 512                              /* 积分区间 [0, 512) 分成 512 个单元 */
#define GRP 64                                 /* 相邻 64 个单元的尖峰个数相同 */
#define WIDTH 3.0517578125e-05                 /* 每个尖峰的半宽，即 2 的负 15 次方 */
#define TOL 1e-8                               /* 自适应细分的绝对误差阈值 */
#define MAXDEP 40                              /* 递归层数的上限，防止病态情形下不收敛 */
#define ROUNDS 5                               /* 每个配置测这么多轮，取最快的一轮 */

static inline double now(void) {               /* 墙上时间，单位是秒 */
  struct timespec t;
  clock_gettime(CLOCK_MONOTONIC, &t);
  return (double)t.tv_sec + 1e-9 * (double)t.tv_nsec;
}

static inline void pin(int cpu) {              /* 把当前线程绑在第 cpu 号逻辑处理器上 */
  cpu_set_t s;
  CPU_ZERO(&s);
  CPU_SET(cpu, &s);
  pthread_setaffinity_np(pthread_self(), sizeof s, &s);
}

static inline uint64_t mix(uint64_t z) {       /* 把一个整数打散成均匀分布的 64 位数 */
  z += 0x9E3779B97F4A7C15ULL;
  z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9ULL;
  z = (z ^ (z >> 27)) * 0x94D049BB133111EBULL;
  return z ^ (z >> 31);
}

/* 第 i 个单元里的尖峰个数，取 1 到 32 之间的 2 的幂，由单元所在的段决定。
   一个单元的耗时大致正比于尖峰个数的平方：被积函数要把所有尖峰加起来，
   而尖峰越多自适应细分的层数也越多。*/
static inline int spikes(long i) { return 1 << (mix((uint64_t)(i / GRP)) % 6); }

/* 被积函数：第 i 个单元里均匀排着 spikes(i) 个半宽为 WIDTH 的洛伦兹峰。*/
static inline double f(double x) {
  long i = (long)x;
  double u = x - (double)i, s = 0;
  int k = spikes(i);
  for (int j = 0; j < k; j++) {
    double d = u - ((double)j + 0.5) / k;
    s += WIDTH / (d * d + WIDTH * WIDTH);
  }
  return s;
}

static inline double simp(double a, double b, double fa, double fm, double fb) {
  return (b - a) / 6.0 * (fa + 4.0 * fm + fb);          /* 一段上的辛普森公式 */
}

_Thread_local long tl_evals, tl_nodes, tl_deep;         /* 本线程做掉的被积函数求值、
                                                           递归节点数与最大递归层数 */

/* 自适应辛普森积分：把 [a, b] 对半分，两半的辛普森值之和与整段的值相差不多就收手，
   否则对两半各自递归。左右两半的和总是按 left + right 这个次序相加，
   所以无论哪条线程算的哪一半，整个积分的结果都逐位相同。*/
static inline double adapt(double a, double b, double fa, double fm, double fb, double whole,
                    int dep) {
  double m = 0.5 * (a + b), lm = 0.5 * (a + m), rm = 0.5 * (m + b);
  double flm = f(lm), frm = f(rm);
  double L = simp(a, m, fa, flm, fm), R = simp(m, b, fm, frm, fb);
  tl_evals += 2;
  tl_nodes++;
  if (MAXDEP - dep > tl_deep) tl_deep = MAXDEP - dep;
  if (dep <= 0 || fabs(L + R - whole) <= TOL) return L + R + (L + R - whole) / 15.0;
  return adapt(a, m, fa, flm, fm, L, dep - 1) + adapt(m, b, fm, frm, fb, R, dep - 1);
}

static inline double cell(long i) {                            /* 第 i 个单元上的积分 */
  double a = (double)i, b = a + 1.0;
  double fa = f(a), fm = f(a + 0.5), fb = f(b);
  tl_evals += 3;
  return adapt(a, b, fa, fm, fb, simp(a, b, fa, fm, fb), MAXDEP);
}

/* 把各单元的结果按同一棵二叉树的次序两两相加。任何一种划分、任何线程数都走这棵树，
   所以各步报出的积分值必须逐位相同。*/
static inline double treesum(const double *r, long lo, long hi) {
  if (hi - lo == 1) return r[lo];
  long mid = (lo + hi) / 2;
  return treesum(r, lo, mid) + treesum(r, mid, hi);
}

#endif
