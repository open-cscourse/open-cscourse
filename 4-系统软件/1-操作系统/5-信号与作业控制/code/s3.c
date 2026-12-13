// 第 3 步：处理函数与主程序共享状态。第一个实验看不加修饰的标志怎样被优化掉，
// 第二个实验看一对必须同时更新的变量怎样被处理函数看到中间状态。
// 用法：s3 plain | s3 atomic | s3 pair | s3 blocked
#define _GNU_SOURCE
#include <signal.h>
#include <stdio.h>
#include <string.h>
#include <stdlib.h>
#include <unistd.h>
#include <sys/time.h>

static int plain_flag;                         // 既不是 volatile 也不是原子类型
static volatile sig_atomic_t atomic_flag;      // 标准规定可以在处理函数里赋值的那个类型

static long count, total;                      // 不变式：total 恒等于 count 乘 10
static int seen_count, seen_total, broken;

static void set_plain(int s) { (void)s; plain_flag = 1; }
static void set_atomic(int s) { (void)s; atomic_flag = 1; }

static void inspect(int s) {                   // 处理函数读走这一对变量，检查不变式
  (void)s;
  seen_count = (int)count;
  seen_total = (int)total;
  broken = (seen_total != seen_count * 10);
}

static void bail(int s) {                      // 兜底：主循环一秒还没出来就认定它卡住了
  (void)s;
  write(STDOUT_FILENO, "step3 stuck\n", 12);
  _exit(7);
}

static void install(int sig, void (*h)(int)) {
  struct sigaction sa;
  memset(&sa, 0, sizeof sa);
  sa.sa_handler = h;
  sigemptyset(&sa.sa_mask);
  if (sigaction(sig, &sa, NULL) < 0) exit(1);
}

static void after(double sec) {
  struct itimerval it = { { 0, 0 }, { (time_t)sec, (suseconds_t)((sec - (int)sec) * 1e6) } };
  setitimer(ITIMER_REAL, &it, NULL);
}

int main(int argc, char **argv) {
  const char *mode = argc > 1 ? argv[1] : "plain";

  if (!strcmp(mode, "plain") || !strcmp(mode, "atomic")) {
    int plain = !strcmp(mode, "plain");
    install(SIGUSR1, plain ? set_plain : set_atomic);
    install(SIGALRM, bail);
    after(1.0);
    pid_t me = getpid();
    if (fork() == 0) { usleep(200000); kill(me, SIGUSR1); _exit(0); }  // 循环跑起来之后才送到
    long spins = 0;
    if (plain) { while (!plain_flag) spins++; }
    else { while (!atomic_flag) spins++; }
    printf("step3 %s left=1 spun=%d\n", mode, spins > 0);
    return 0;
  }

  if (!strcmp(mode, "pair") || !strcmp(mode, "blocked")) {
    int guard = !strcmp(mode, "blocked");
    install(SIGUSR1, inspect);
    sigset_t mask, prev;
    sigemptyset(&mask);
    sigaddset(&mask, SIGUSR1);
    if (guard) sigprocmask(SIG_BLOCK, &mask, &prev);   // 临界区内先把它挡在门外
    count += 1;
    kill(getpid(), SIGUSR1);                   // 打扰正好落在两条赋值语句之间
    total += 10;
    if (guard) sigprocmask(SIG_SETMASK, &prev, NULL);  // 出了临界区再放它进来
    printf("step3 %s seen=(%d,%d) broken=%d\n", mode, seen_count, seen_total, broken);
    return 0;
  }
  return 2;
}
