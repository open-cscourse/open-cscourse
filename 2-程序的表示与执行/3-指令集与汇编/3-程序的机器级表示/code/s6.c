/* 第 6 步：尾调用。同一份 rec.c 编两次，只差一个开关，看栈还会不会长。 */
#include <stdio.h>
#include <sys/wait.h>
#include <unistd.h>
#include "rec.h"
#include "trace.h"

/* 在子进程里递归 n 层，回答它是正常返回还是被信号打死 */
static int survives(int (*f)(int, int), int n) {
  fflush(stdout);
  pid_t pid = fork();
  if (pid == 0) _exit(f(x0[0], n) == 0 ? 1 : 0);
  int st = 0;
  waitpid(pid, &st, 0);
  return !WIFSIGNALED(st);
}

int main(void) {
  deep_up(x0[0], 0);
  long u0 = bottom_up;
  deep_up(x0[0], 100);
  long u100 = bottom_up;
  deep_down(x0[0], 0);
  long d0 = bottom_down;
  deep_down(x0[0], 100);
  long d100 = bottom_down;
  printf("up_frame=%ld down_frame=%ld\n", (u0 - u100) / 100, (d0 - d100) / 100);

  trace_begin((const void *)deep_up, 128);
  int v = deep_up(x0[0], 8);
  long nu = trace_end();
  trace_begin((const void *)deep_down, 128);
  int w = deep_down(x0[0], 8);
  long nd = trace_end();
  printf("insns8 up=%ld down=%ld v=%d same=%d\n", nu, nd, v, v == w);

  printf("million up=%d down=%d\n",
         survives(deep_up, 1000000), survives(deep_down, 1000000));
  return 0;
}
