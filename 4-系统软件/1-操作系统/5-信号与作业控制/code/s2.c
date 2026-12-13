// 第 2 步：处理函数里能调什么。先让它调两个不可重入的函数，看主流程被坏成什么样；
// 再写一个只用安全调用的版本；最后测被信号打断的慢系统调用什么时候返回 EINTR、什么时候重启。
#define _GNU_SOURCE
#include <errno.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>
#include <sys/time.h>

static void install(int sig, void (*h)(int), int flags) {
  struct sigaction sa;
  memset(&sa, 0, sizeof sa);
  sa.sa_handler = h;
  sigemptyset(&sa.sa_mask);
  sa.sa_flags = flags;
  if (sigaction(sig, &sa, NULL) < 0) { perror("sigaction"); exit(1); }
}

// 处理函数借用了 strtok 内部那一份静态游标，主流程的遍历因此被劫持。
static void unsafe_strtok(int sig) {
  (void)sig;
  static char other[] = "X Y";
  for (char *t = strtok(other, " "); t; t = strtok(NULL, " ")) { }
}

// 处理函数绕过 stdio 的缓冲直接写描述符，两路输出的先后于是与程序里的顺序相反。
static void unsafe_stdio(int sig) {
  (void)sig;
  write(STDOUT_FILENO, "[handler]", 9);
}

// 只调用 write 和 _exit，两者都在 POSIX 规定的可异步信号安全函数表里。
static void safe_handler(int sig) {
  int saved = errno;                           // 系统调用会改写 errno，进出各存取一次
  char msg[32] = "[safe sig=";
  msg[10] = (char)('0' + sig / 10);
  msg[11] = (char)('0' + sig % 10);
  memcpy(msg + 12, "]", 2);
  write(STDOUT_FILENO, msg, 13);
  errno = saved;
}

static void noop(int sig) { (void)sig; }

static void after(double sec) {                // sec 秒之后送来一个 SIGALRM
  struct itimerval it = { { 0, 0 }, { (time_t)sec, (suseconds_t)((sec - (int)sec) * 1e6) } };
  setitimer(ITIMER_REAL, &it, NULL);
}

static double now(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return ts.tv_sec + ts.tv_nsec * 1e-9;
}

int main(void) {
  char text[] = "a b c d e";
  install(SIGUSR1, unsafe_strtok, 0);
  printf("step2 tokens=");
  for (char *t = strtok(text, " "); t; t = strtok(NULL, " ")) {
    printf("%s", t);
    if (!strcmp(t, "a")) raise(SIGUSR1);       // 第一个词之后挨一下打扰
  }
  printf("\n");

  install(SIGUSR1, unsafe_stdio, 0);
  printf("[main]");                            // 还躺在 stdio 的缓冲区里
  raise(SIGUSR1);
  printf("\n");
  fflush(stdout);

  install(SIGUSR1, safe_handler, 0);
  raise(SIGUSR1);
  printf("\n");

  int fd[2];
  if (pipe(fd)) return 1;
  install(SIGALRM, noop, 0);                   // 不带 SA_RESTART
  after(0.1);
  char buf[8];
  double t0 = now();
  ssize_t n = read(fd[0], buf, 1);             // 管道是慢设备，读空管道会一直等
  printf("step2 norestart n=%zd errno=%d(%s) wait=%.2f\n", n, errno,
         errno == EINTR ? "EINTR" : strerror(errno), now() - t0);

  pid_t w = fork();                            // 让另一个进程在 0.4 秒后喂一个字节进来
  if (w == 0) { usleep(400000); write(fd[1], "z", 1); _exit(0); }
  install(SIGALRM, noop, SA_RESTART);          // 这次带上 SA_RESTART
  after(0.1);
  t0 = now();
  n = read(fd[0], buf, 1);                     // 0.1 秒时被打断，但内核自动重发这次调用
  printf("step2 restart n=%zd wait=%.2f\n", n, now() - t0);

  install(SIGALRM, noop, SA_RESTART);          // SA_RESTART 对某些调用无效
  after(0.1);
  struct timespec req = { 0, 500000000 }, rem;
  t0 = now();
  int r = nanosleep(&req, &rem);
  printf("step2 nanosleep r=%d errno=%d(%s) wait=%.2f left=%.2f\n", r, errno,
         errno == EINTR ? "EINTR" : strerror(errno), now() - t0,
         rem.tv_sec + rem.tv_nsec * 1e-9);
  return 0;
}
