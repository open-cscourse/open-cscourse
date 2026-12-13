/* 本小节各步共用的小工具：计时、绑核、读 /proc 下的计数。 */
#ifndef COMMON_H
#define COMMON_H
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <sched.h>
#include <time.h>
#include <x86intrin.h>

/* 单调时钟，返回秒 */
static inline double now(void) {
  struct timespec t;
  clock_gettime(CLOCK_MONOTONIC, &t);
  return t.tv_sec + t.tv_nsec * 1e-9;
}

/* 把调用它的线程绑到第 cpu 号逻辑处理器上 */
static inline void pin(int cpu) {
  cpu_set_t s;
  CPU_ZERO(&s);
  CPU_SET(cpu, &s);
  sched_setaffinity(0, sizeof s, &s);
}

/* 从 /proc/self/status 里读一个字段的第一个整数，读不到返回 -1 */
static inline long status_field(const char *key) {
  FILE *f = fopen("/proc/self/status", "r");
  char line[256];
  long v = -1;
  if (!f) return -1;
  while (fgets(line, sizeof line, f))
    if (strncmp(line, key, strlen(key)) == 0) { v = atol(strchr(line, ':') + 1); break; }
  fclose(f);
  return v;
}
#endif
