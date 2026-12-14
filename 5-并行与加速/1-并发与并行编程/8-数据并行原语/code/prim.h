/* 本小节各步共用的部分：计时、绑定逻辑处理器、散列、线程的创建与汇合，以及几个
   原语的串行参考实现。编译：cc -std=c11 -O2 -pthread -lm，各步的源文件见 m0.c 到 m4.c。*/
#ifndef PRIM_H
#define PRIM_H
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

#define ROUNDS 9                               /* 每个配置测这么多轮，取最快的一轮 */
#define MAXTHR 4                               /* 本机只有 4 个逻辑处理器 */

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

/* 开 p 条线程，第 i 条拿到 args 里的第 i 个元素，做完再全部汇合。
   每条线程自己按 arg 里的编号绑核：本机 0 号与 1 号落在两个不同的物理核上。*/
static inline void para(int p, void *(*fn)(void *), void *args, size_t sz) {
  pthread_t th[MAXTHR];
  for (int i = 1; i < p; i++) pthread_create(&th[i], NULL, fn, (char *)args + (size_t)i * sz);
  fn(args);                                    /* 第 0 条就用主线程，少一次创建 */
  for (int i = 1; i < p; i++) pthread_join(th[i], NULL);
}

/* 把 n 个数两两相加成一棵二叉树：工作量仍是 n-1 次加法，深度降到 ceil(log2 n)。*/
static inline float treesum(const float *a, long lo, long hi) {
  if (hi - lo == 1) return a[lo];
  long mid = lo + (hi - lo) / 2;
  return treesum(a, lo, mid) + treesum(a, mid, hi);
}

/* 从头累加到尾：工作量同样是 n-1 次加法，但每一次都要等上一次的结果，深度是 n-1。*/
static inline float linsum(const float *a, long n) {
  float s = 0;
  for (long i = 0; i < n; i++) s += a[i];
  return s;
}

static inline double best(const double *t, int k) {   /* 多轮里最快的一轮 */
  double m = t[0];
  for (int i = 1; i < k; i++) if (t[i] < m) m = t[i];
  return m;
}

#endif
