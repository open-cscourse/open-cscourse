/* 本小节各步共用的计时、绑核与线程辅助。所有实验都在同一台机器上跑，
   处理器是四个逻辑核（两个物理核各带两个超线程），时间戳计数器频率恒定。 */
#ifndef BENCH_H
#define BENCH_H

#define _GNU_SOURCE
#include <pthread.h>
#include <sched.h>
#include <stdatomic.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>
#include <x86intrin.h>

#define MAXT 16
#define LINE 64                                /* 本机的缓存行是 64 字节 */

/* 把当前线程绑到第 c 个逻辑核上。0 与 1 是两个不同的物理核，2 与 3 分别是它们的超线程。 */
static inline void pin(int c) {
  cpu_set_t s;
  CPU_ZERO(&s);
  CPU_SET(c % (int)sysconf(_SC_NPROCESSORS_ONLN), &s);
  pthread_setaffinity_np(pthread_self(), sizeof s, &s);
}

static inline uint64_t cycles(void) { return __rdtsc(); }

static inline double wall_us(void) {
  struct timespec t;
  clock_gettime(CLOCK_MONOTONIC, &t);
  return (double)t.tv_sec * 1e6 + (double)t.tv_nsec / 1e3;
}

static inline double thread_cpu_us(void) {
  struct timespec t;
  clock_gettime(CLOCK_THREAD_CPUTIME_ID, &t);
  return (double)t.tv_sec * 1e6 + (double)t.tv_nsec / 1e3;
}

static inline void nap_us(long us) {
  struct timespec t = { us / 1000000, (us % 1000000) * 1000 };
  nanosleep(&t, NULL);
}

/* 空转指定的微秒数，用来充当长度可调的临界区。 */
static inline void burn_us(double us) {
  double end = wall_us() + us;
  while (wall_us() < end)
    ;
}

#endif
