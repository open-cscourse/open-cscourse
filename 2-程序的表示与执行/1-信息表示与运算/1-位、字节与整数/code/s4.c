/* 第 4 步：无符号回绕是良定义的，有符号溢出不是，差别看得见。 */
#define _POSIX_C_SOURCE 200809L
#include <limits.h>
#include <stdint.h>
#include <stdio.h>
#include <sys/wait.h>
#include <unistd.h>
#include "ovf.h"

/* 那个会不会停都说不准的循环放进子进程跑，给它一秒钟。超时就被 SIGALRM 打死。 */
static void run_pow2(void) {
  fflush(stdout);
  pid_t pid = fork();
  if (pid == 0) {
    alarm(1);
    printf("pow2=%d\n", pow2_steps(1));
    fflush(stdout);
    _exit(0);
  }
  int st = 0;
  waitpid(pid, &st, 0);
  if (WIFSIGNALED(st)) printf("pow2=timeout signal=%d\n", WTERMSIG(st));
}

int main(void) {
  /* 无符号的结果按比最大值大一的那个数取模，这是标准明文规定的。 */
  unsigned u = UINT_MAX;
  printf("umax_plus1=%u umin_minus1=%u\n", u + 1, 0u - 1);

  /* 两个 16 位无符号数相乘，先各自被整型提升成 int，乘积 2500000000
     装不进 int，于是这其实是一次有符号溢出。 */
  uint16_t a = 50000, b = 50000;
  printf("u16_mul=%d\n", a * b);

  /* 同一个表达式，优化级别不同，答案就不同。 */
  printf("plus1_int=%d plus1_unsigned=%d\n", plus1_greater(INT_MAX), uplus1_greater(UINT_MAX));
  printf("bad_check=%d good_check=%d\n", bad_overflow_check(INT_MAX, 1),
         good_overflow_check(INT_MAX, 1));

  /* 编译器自带的判断，它既不越界又只用一条加法指令。 */
  int sum;
  printf("builtin=%d\n", __builtin_add_overflow(INT_MAX, 1, &sum));

  run_pow2();
  return 0;
}
