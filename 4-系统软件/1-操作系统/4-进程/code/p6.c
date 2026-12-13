/* 第 6 步：别的创建方式与代价。
 * 在一个已经占用 <MiB> 内存的进程里，分别用 fork 加 execve、vfork 加 execve、posix_spawn
 * 启动同一个小程序若干次，比较每次的耗时。用法：p6 <MiB> <次数> */
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <time.h>
#include <spawn.h>
#include <sys/wait.h>

extern char **environ;
static char *prog = (char *)"/bin/true";

static double now(void) {
  struct timespec t;
  clock_gettime(CLOCK_MONOTONIC, &t);
  return t.tv_sec + t.tv_nsec * 1e-9;
}

static void by_fork(void) {
  char *av[] = { prog, NULL };
  pid_t kid = fork();
  if (kid == 0) { execve(prog, av, environ); _exit(127); }
  int st;
  waitpid(kid, &st, 0);
}

static void by_vfork(void) {
  char *av[] = { prog, NULL };
  pid_t kid = vfork();                                /* 借用父进程的地址空间，父进程挂起 */
  if (kid == 0) { execve(prog, av, environ); _exit(127); }
  int st;
  waitpid(kid, &st, 0);
}

static void by_spawn(void) {
  char *av[] = { prog, NULL };
  pid_t kid;
  if (posix_spawn(&kid, prog, NULL, NULL, av, environ) != 0) return;
  int st;
  waitpid(kid, &st, 0);
}

static double measure(void (*f)(void), int n) {
  double t0 = now();
  for (int i = 0; i < n; i++) f();
  return (now() - t0) / n * 1e3;                      /* 每次多少毫秒 */
}

int main(int argc, char **argv) {
  long mib = argc > 1 ? atol(argv[1]) : 1;
  int n = argc > 2 ? atoi(argv[2]) : 50;
  static volatile char *buf;
  buf = malloc(mib * 1024 * 1024);
  if (!buf) return 1;
  for (long i = 0; i < mib * 1024 * 1024; i += 4096) buf[i] = 1;
  by_fork();                                          /* 先跑一次，把动态库的页都调进来 */
  printf("占用 %4ld MiB：fork+execve %.3f 毫秒，vfork+execve %.3f 毫秒，posix_spawn %.3f 毫秒\n",
         mib, measure(by_fork, n), measure(by_vfork, n), measure(by_spawn, n));
  return 0;
}
