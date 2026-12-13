// 第 1 步：自己接管。装一个处理函数，看清它在哪个栈上执行、返回之后主流程从哪里接着走，
// 再用一个会丢信号的实验测出同种信号在处理期间被屏蔽、而且多次送达并不排队。
#define _GNU_SOURCE
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

static volatile sig_atomic_t runs;             // 处理函数被执行的次数
static char *main_frame;                       // 主流程某个局部变量的地址
static char *alt_lo, *alt_hi;                  // 备用信号栈的两端
static int blocked_self, pending_self, on_alt;
static long gap;

static void handler(int sig) {
  char here;                                   // 处理函数自己的一个局部变量
  runs++;
  gap = main_frame - &here;                    // 两个栈帧的距离
  on_alt = (&here >= alt_lo && &here < alt_hi);
  sigset_t cur, pend;
  sigprocmask(SIG_BLOCK, NULL, &cur);          // 处理期间自己这一种是不是被屏蔽着
  blocked_self = sigismember(&cur, sig);
  sigpending(&pend);                           // 还有没有同种信号在排队
  pending_self = sigismember(&pend, sig);
}

static void install(int sig, int flags) {
  struct sigaction sa;
  memset(&sa, 0, sizeof sa);
  sa.sa_handler = handler;
  sigemptyset(&sa.sa_mask);                    // 除了本信号之外不额外屏蔽别的
  sa.sa_flags = flags;
  if (sigaction(sig, &sa, NULL) < 0) { perror("sigaction"); exit(1); }
}

int main(void) {
  char frame;
  main_frame = &frame;

  install(SIGUSR1, 0);
  volatile long i = 0;
  raise(SIGUSR1);                              // 打断发生在这一行与下一行之间
  i++;                                         // 处理函数返回之后，主流程从这里接着走
  printf("step1 runs=%d resumed=%ld onalt=%d samestack=%d gap=%ld\n", runs, i, on_alt,
         gap > 0 && gap < 8192, gap);
  printf("step1 blocked_self=%d pending_self=%d\n", blocked_self, pending_self);

  static char stack[64 * 1024];            // glibc 2.34 起 SIGSTKSZ 不再是常量，这里自己定一个
  stack_t ss = { .ss_sp = stack, .ss_size = sizeof stack, .ss_flags = 0 };
  alt_lo = stack;
  alt_hi = stack + sizeof stack;
  if (sigaltstack(&ss, NULL) < 0) { perror("sigaltstack"); return 1; }
  install(SIGUSR1, SA_ONSTACK);                // 换到备用信号栈上执行
  raise(SIGUSR1);
  printf("step1 onalt=%d gap=%ld altsize=%zu\n", on_alt, gap, sizeof stack);

  install(SIGUSR1, 0);
  sigset_t mask, prev;
  sigemptyset(&mask);
  sigaddset(&mask, SIGUSR1);
  sigprocmask(SIG_BLOCK, &mask, &prev);        // 屏蔽起来，然后连送五次
  runs = 0;
  for (int k = 0; k < 5; k++) raise(SIGUSR1);
  sigset_t pend;
  sigpending(&pend);
  int pending_now = sigismember(&pend, SIGUSR1);
  sigprocmask(SIG_SETMASK, &prev, NULL);       // 解除屏蔽，积压的信号在这一刻送达
  printf("step1 sent=5 pending=%d delivered=%d\n", pending_now, runs);
  return 0;
}
