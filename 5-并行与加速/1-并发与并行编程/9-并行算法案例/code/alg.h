/* 本小节各步共用的部分：计时、绑定逻辑处理器、随机数，以及一个最小的派生汇合运行时。
   运行时的结构与 5.1.7 第 2、3 步相同：每条线程一个双端队列，主人在队尾推入和取出，
   小偷从队头取；汇合点上自己那一半若已被偷走，就边等边干别的活。
   编译：cc -std=c11 -O2 -pthread -lm，各步的源文件见 s0.c 到 s3.c。*/
#ifndef ALG_H
#define ALG_H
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

#define MAXTHR 8
#define MAXQ 1024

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

/* 起 p 条线程各跑一遍 body，再全部汇合。阶段之间的对齐就靠一轮一轮地起和收。*/
typedef struct { int id, cpu, phase; void *aux; } Seg;

static inline void para(int p, void *(*body)(void *), Seg *arg) {
  pthread_t th[MAXTHR];
  for (int i = 1; i < p; i++) pthread_create(&th[i], NULL, body, &arg[i]);
  body(&arg[0]);
  for (int i = 1; i < p; i++) pthread_join(th[i], NULL);
}

#define CUT 64                                 /* 递归到 64 个元素以下改用插入排序 */

static inline void isort(uint32_t *a, long n) {       /* 小段用插入排序，避免递归到 1 */
  for (long i = 1; i < n; i++) {
    uint32_t v = a[i];
    long j = i;
    while (j > 0 && a[j - 1] > v) { a[j] = a[j - 1]; j--; }
    a[j] = v;
  }
}

/* 串行归并：两段各自有序，按下标各推进一个游标，每次取小的那一个写出去。
   这一步的工作量是 hi−lo 次比较与搬运，而且每一次都要等上一次定出游标的位置。*/
static inline void merge(const uint32_t *b, long lo, long mid, long hi, uint32_t *a) {
  long i = lo, j = mid, k = lo;
  while (i < mid && j < hi) a[k++] = (b[i] <= b[j]) ? b[i++] : b[j++];
  while (i < mid) a[k++] = b[i++];
  while (j < hi) a[k++] = b[j++];
}

/* 串行归并排序。约定进入时 a 与 b 在 [lo, hi) 上内容相同，返回时 a 上这一段有序。
   两次递归交换 a 与 b 的角色，所以整个过程里一次多余的拷贝也没有。*/
static inline void msort(uint32_t *a, uint32_t *b, long lo, long hi) {
  if (hi - lo <= CUT) { isort(a + lo, hi - lo); return; }
  long mid = lo + (hi - lo) / 2;
  msort(b, a, lo, mid);
  msort(b, a, mid, hi);
  merge(b, lo, mid, hi, a);
}

static inline int cmp_u32(const void *a, const void *b) {
  uint32_t x = *(const uint32_t *)a, y = *(const uint32_t *)b;
  return x < y ? -1 : x > y;
}

#endif
