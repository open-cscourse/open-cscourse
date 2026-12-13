/* 第 1 步：多路复用。n 个只会死循环计数的进程绑在同一个处理器上，
   各自报告自己推进了多少、占用了多少处理器时间、被强行抢走过多少次。
   最后一个参数给最后一个进程换一个 nice 值：机制没有变，分配的策略变了。
   用法：m1 [进程数] [运行秒数] [是否绑核] [最后一个进程的 nice 值] */
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <sched.h>
#include <time.h>
#include <unistd.h>
#include <sys/resource.h>
#include <sys/wait.h>

static double now(void) {
  struct timespec t;
  clock_gettime(CLOCK_MONOTONIC, &t);        /* 走 vDSO，不是系统调用 */
  return t.tv_sec + t.tv_nsec * 1e-9;
}

int main(int argc, char **argv) {
  int n = argc > 1 ? atoi(argv[1]) : 2;
  double secs = argc > 2 ? atof(argv[2]) : 1.0;
  int pin = argc > 3 ? atoi(argv[3]) : 1;
  int nice_last = argc > 4 ? atoi(argv[4]) : 0;
  fflush(NULL);
  double t0 = now();
  for (int i = 0; i < n; i++) {
    if (fork() != 0) continue;
    if (pin) {                               /* 都绑到 0 号处理器上，逼它们共享一个核 */
      cpu_set_t set;
      CPU_ZERO(&set);
      CPU_SET(0, &set);
      sched_setaffinity(0, sizeof set, &set);
    }
    int mine = (i == n - 1) ? nice_last : 0;
    if (mine && nice(mine) == -1) _exit(1);  /* 调低自己的优先级 */
    volatile long c = 0;
    double start = now();
    while (now() - start < secs)
      for (int k = 0; k < 10000; k++) c++;   /* 纯计算，一次系统调用也不做 */
    struct rusage ru;
    getrusage(RUSAGE_SELF, &ru);
    double cpu = ru.ru_utime.tv_sec + ru.ru_utime.tv_usec * 1e-6
               + ru.ru_stime.tv_sec + ru.ru_stime.tv_usec * 1e-6;
    printf("第 %d 个 nice=%d 计数=%ld 墙上时间=%.3f 处理器时间=%.3f 被抢走=%ld 次 主动让出=%ld 次 平均时间片=%.2f 毫秒\n",
           i, mine, (long)c, now() - start, cpu, ru.ru_nivcsw, ru.ru_nvcsw,
           ru.ru_nivcsw ? cpu * 1e3 / (double)ru.ru_nivcsw : 0.0);
    fflush(NULL);
    _exit(0);
  }
  while (wait(NULL) > 0) continue;
  printf("%d 个进程，墙上一共过去 %.3f 秒\n", n, now() - t0);
  return 0;
}
