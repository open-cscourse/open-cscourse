// 第 4 步：正确地等。同一个“等一个信号到来”的任务用五种写法实现，
// 每种都量出等待的墙上时间和耗掉的处理器时间，并暴露各自的毛病。
// 用法：s4 busy | poll | pause | suspend | sigwait | fdloop
#define _GNU_SOURCE
#include <errno.h>
#include <poll.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>
#include <sys/resource.h>
#include <sys/signalfd.h>
#include <sys/time.h>
#include <sys/wait.h>

static volatile sig_atomic_t got;

static void mark(int s) { (void)s; got = 1; }
static volatile sig_atomic_t rescued;
static void bail(int s) { (void)s; rescued = 1; }

static void install(int sig, void (*h)(int)) {
  struct sigaction sa;
  memset(&sa, 0, sizeof sa);
  sa.sa_handler = h;
  sigemptyset(&sa.sa_mask);
  if (sigaction(sig, &sa, NULL) < 0) exit(1);
}

static double wall(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return ts.tv_sec + ts.tv_nsec * 1e-9;
}

static double cpu(void) {                      // 自己用掉的用户态加内核态时间
  struct rusage r;
  getrusage(RUSAGE_SELF, &r);
  return r.ru_utime.tv_sec + r.ru_utime.tv_usec * 1e-6
       + r.ru_stime.tv_sec + r.ru_stime.tv_usec * 1e-6;
}

static pid_t sender(double delay, int sig) {   // delay 秒之后由另一个进程送来一个信号
  pid_t me = getpid(), p = fork();
  if (p == 0) { usleep((useconds_t)(delay * 1e6)); kill(me, sig); _exit(0); }
  return p;
}

int main(int argc, char **argv) {
  const char *mode = argc > 1 ? argv[1] : "busy";
  sigset_t mask, prev;
  sigemptyset(&mask);
  sigaddset(&mask, SIGUSR1);
  double t0, c0;

  if (!strcmp(mode, "busy") || !strcmp(mode, "poll")) {
    install(SIGUSR1, mark);
    sender(0.2, SIGUSR1);
    t0 = wall(), c0 = cpu();
    if (!strcmp(mode, "busy")) { while (!got) ; }        // 忙等：把一个核烧满
    else { while (!got) sleep(1); }                      // 处理函数一跑，这次 sleep 就提前返回了
    printf("step4 %s wall=%.2f cpu=%.2f\n", mode, wall() - t0, cpu() - c0);
    return 0;
  }

  if (!strcmp(mode, "pollpid")) {              // 不用信号，改成定期查一次：代价是一整个周期
    pid_t p = fork();
    if (p == 0) { usleep(200000); _exit(0); }
    t0 = wall(), c0 = cpu();
    while (waitpid(-1, NULL, WNOHANG) <= 0) sleep(1);
    printf("step4 pollpid wall=%.2f cpu=%.2f\n", wall() - t0, cpu() - c0);
    return 0;
  }

  if (!strcmp(mode, "pause") || !strcmp(mode, "suspend")) {
    install(SIGUSR1, mark);
    install(SIGALRM, bail);
    sigprocmask(SIG_BLOCK, &mask, &prev);      // 先屏蔽，再做自己的事
    sender(0.1, SIGUSR1);                      // 信号在屏蔽期间就到了，成为待处理
    usleep(300000);
    t0 = wall(), c0 = cpu();
    alarm(1);                                  // 万一睡死，一秒后把它叫醒
    if (!strcmp(mode, "pause")) {
      sigprocmask(SIG_SETMASK, &prev, NULL);   // 解除屏蔽，处理函数在这一行里就跑完了
      pause();                                 // 再等的是下一个信号，前一个已经错过
    } else {
      while (!got) sigsuspend(&prev);          // 解除屏蔽和挂起之间没有缝
    }
    alarm(0);
    printf("step4 %s got=%d rescued=%d wall=%.2f cpu=%.2f\n", mode, got, rescued,
           wall() - t0, cpu() - c0);
    return 0;
  }

  if (!strcmp(mode, "sigwait")) {
    sigprocmask(SIG_BLOCK, &mask, NULL);       // 不装处理函数，信号只在这里取走
    sender(0.2, SIGUSR1);
    t0 = wall(), c0 = cpu();
    int sig = 0;
    if (sigwait(&mask, &sig)) return 1;
    printf("step4 sigwait sig=%d wall=%.2f cpu=%.2f\n", sig, wall() - t0, cpu() - c0);
    return 0;
  }

  if (!strcmp(mode, "fdloop")) {
    int fd[2];
    if (pipe(fd)) return 1;
    sigprocmask(SIG_BLOCK, &mask, NULL);       // 必须先屏蔽，否则默认动作先一步生效
    int sfd = signalfd(-1, &mask, SFD_CLOEXEC);
    if (sfd < 0) { perror("signalfd"); return 1; }
    sender(0.2, SIGUSR1);
    pid_t w = fork();
    if (w == 0) { usleep(400000); write(fd[1], "z", 1); _exit(0); }
    struct pollfd pfd[2] = { { sfd, POLLIN, 0 }, { fd[0], POLLIN, 0 } };
    t0 = wall();
    for (int done = 0; done < 2; ) {
      if (poll(pfd, 2, 2000) <= 0) break;       // 同一个事件循环里等信号也等数据
      if (pfd[0].revents & POLLIN) {
        struct signalfd_siginfo si;
        if (read(sfd, &si, sizeof si) == (ssize_t)sizeof si)
          printf("step4 fdloop signal=%u from=%u at=%.2f\n", si.ssi_signo, si.ssi_pid, wall() - t0);
        pfd[0].fd = -1, done++;
      }
      if (pfd[1].revents & POLLIN) {
        char b;
        if (read(fd[0], &b, 1) == 1) printf("step4 fdloop byte=%c at=%.2f\n", b, wall() - t0);
        pfd[1].fd = -1, done++;
      }
    }
    return 0;
  }
  return 2;
}
