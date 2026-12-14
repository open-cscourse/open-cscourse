/* 本小节各步共用的部分：计时、绑定逻辑处理器、被并行化的那个计算，以及多轮取最好的一轮。
   编译：cc -std=c11 -O2 -pthread，各步的源文件见 p0.c 到 p5.c，C++ 的一版见 cpp.cpp。*/
#ifndef PAR_H
#define PAR_H
#ifndef _GNU_SOURCE
#define _GNU_SOURCE
#endif
#include <errno.h>
#include <pthread.h>
#include <sched.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#define NBASE 100000000L                       /* 基准规模：一亿个样本，串行约 0.5 秒 */
#define ROUNDS 7                               /* 每个配置测这么多轮，取最快的一轮 */

static inline double now(void) {               /* 墙上时间，单位是秒 */
  struct timespec t;
  clock_gettime(CLOCK_MONOTONIC, &t);
  return (double)t.tv_sec + 1e-9 * (double)t.tv_nsec;
}

static inline double cpu_now(void) {           /* 本进程用掉的处理器时间 */
  struct timespec t;
  clock_gettime(CLOCK_PROCESS_CPUTIME_ID, &t);
  return (double)t.tv_sec + 1e-9 * (double)t.tv_nsec;
}

static inline void pin(int cpu) {              /* 把当前线程绑在第 cpu 号逻辑处理器上 */
  cpu_set_t s;
  CPU_ZERO(&s);
  CPU_SET(cpu, &s);
  pthread_setaffinity_np(pthread_self(), sizeof s, &s);
}

/* 把一个整数打散成一个均匀分布的 64 位数。第 j 个样本只由它的序号算出，
   所以无论把样本区间切成几段、交给几条线程，数出来的命中数都逐位相同。*/
static inline uint64_t mix(uint64_t z) {
  z += 0x9E3779B97F4A7C15ULL;
  z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9ULL;
  z = (z ^ (z >> 27)) * 0x94D049BB133111EBULL;
  return z ^ (z >> 31);
}

/* 蒙特卡洛积分的核：数出序号在 [lo, hi) 的样本里有多少个落在单位圆内。
   命中数除以样本数乘 4 就是圆周率的估计值。*/
static inline long hits(long lo, long hi) {
  long c = 0;
  for (long j = lo; j < hi; j++) {
    double x = (double)(mix(2 * (uint64_t)j) >> 11) * 0x1p-53;
    double y = (double)(mix(2 * (uint64_t)j + 1) >> 11) * 0x1p-53;
    if (x * x + y * y < 1.0) c++;
  }
  return c;
}

#endif
