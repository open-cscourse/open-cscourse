/* 第 5 步：进出内核要多少钱。一次普通函数调用、一次最便宜的系统调用、
   一次不跨进程的管道读写、一次跨进程的管道往返，都在同一个处理器上测。
   每项重复若干轮取最小值，因为机器上还有别人在跑，只有最小值接近真值。
   用法：m5 [每轮重复次数] [轮数] */
#define _GNU_SOURCE
#include <sched.h>
#include <stdio.h>
#include <stdlib.h>
#include <time.h>
#include <unistd.h>
#include <sys/syscall.h>
#include <sys/wait.h>

static double now(void) {
  struct timespec t;
  clock_gettime(CLOCK_MONOTONIC, &t);
  return t.tv_sec + t.tv_nsec * 1e-9;
}

static void pin(int cpu) {
  cpu_set_t set;
  CPU_ZERO(&set);
  CPU_SET(cpu, &set);
  sched_setaffinity(0, sizeof set, &set);
}

static double best(double old, double t, long n) {    /* 每次操作的纳秒数，取最小的一轮 */
  double v = t / (double)n * 1e9;
  return v < old ? v : old;
}

static long sink;
static long __attribute__((noinline)) addone(long x) { return x + 1; }

int main(int argc, char **argv) {
  long n = argc > 1 ? atol(argv[1]) : 200000;
  int rounds = argc > 2 ? atoi(argv[2]) : 7;
  long m = n / 4;
  char b = 0;
  double t, call = 1e18, sc = 1e18, one = 1e18, rt = 1e18;
  int self[2], a2b[2], b2a[2];
  pin(0);
  if (pipe(self) || pipe(a2b) || pipe(b2a)) return 1;

  pid_t kid = fork();
  if (kid == 0) {                                    /* 对面那一半 */
    pin(0);
    for (long i = 0; i < (long)rounds * m; i++)
      if (read(a2b[0], &b, 1) != 1 || write(b2a[1], &b, 1) != 1) _exit(1);
    _exit(0);
  }

  for (int r = 0; r < rounds; r++) {
    t = now();
    for (long i = 0; i < n; i++) sink = addone(sink);
    call = best(call, now() - t, n);

    t = now();
    for (long i = 0; i < n; i++) syscall(SYS_getpid); /* 内核里只是读一个字段 */
    sc = best(sc, now() - t, n);

    t = now();
    for (long i = 0; i < n; i++) {                   /* 两次系统调用，不换进程 */
      if (write(self[1], &b, 1) != 1 || read(self[0], &b, 1) != 1) return 1;
    }
    one = best(one, now() - t, n);

    t = now();
    for (long i = 0; i < m; i++) {                   /* 每一轮往返都要换两次进程 */
      if (write(a2b[1], &b, 1) != 1 || read(b2a[0], &b, 1) != 1) return 1;
    }
    rt = best(rt, now() - t, m);
  }
  wait(NULL);

  printf("函数调用 %.1f 纳秒\n", call);
  printf("getpid 系统调用 %.0f 纳秒\n", sc);
  printf("管道上写一次读一次（同一进程）%.0f 纳秒\n", one);
  printf("跨进程往返一次 %.0f 纳秒，减去四次系统调用，一次上下文切换约 %.0f 纳秒\n",
         rt, (rt - 2 * one) / 2);
  printf("一次系统调用是一次函数调用的 %.0f 倍\n", sc / call);
  return 0;
}
