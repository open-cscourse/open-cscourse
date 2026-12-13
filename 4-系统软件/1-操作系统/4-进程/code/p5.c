/* 第 5 步：管道。容量、写满时的阻塞、关闭写端之后的文件结束、关闭读端之后的 SIGPIPE。
 * 用法：p5 cap | p5 block | p5 eof | p5 sigpipe
 * 所有可能阻塞的地方都用 poll 加超时或者非阻塞标志兜住，程序不会卡死。 */
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <fcntl.h>
#include <poll.h>
#include <limits.h>
#include <signal.h>
#include <time.h>
#include <errno.h>
#include <sys/ioctl.h>
#include <sys/wait.h>

static double now(void) {
  struct timespec t;
  clock_gettime(CLOCK_MONOTONIC, &t);
  return t.tv_sec + t.tv_nsec * 1e-9;
}

static int cap(void) {
  int p[2];
  if (pipe(p) < 0) return 1;
  printf("新管道的容量 F_GETPIPE_SZ = %d 字节，PIPE_BUF = %d 字节\n",
         fcntl(p[1], F_GETPIPE_SZ), PIPE_BUF);
  fcntl(p[1], F_SETFL, O_NONBLOCK);                   /* 写满之后立刻报错而不是等着 */
  long written = 0;
  char c = 'x';
  while (write(p[1], &c, 1) == 1) written++;
  int pending = 0;
  ioctl(p[0], FIONREAD, &pending);
  printf("一个字节一个字节地写，写进 %ld 个之后 errno=%d，读端看到 %d 个字节待读\n",
         written, errno, pending);
  close(p[0]); close(p[1]);
  /* 容量可以调，但调小到装不下已经缓冲的数据时会失败，所以换一个空管道来试 */
  if (pipe(p) < 0) return 1;
  int small = fcntl(p[1], F_SETPIPE_SZ, 4096) < 0 ? -1 : fcntl(p[1], F_GETPIPE_SZ);
  int big = fcntl(p[1], F_SETPIPE_SZ, 1048576) < 0 ? -1 : fcntl(p[1], F_GETPIPE_SZ);
  printf("空管道调成 4096 之后容量 %d，调成 1048576 之后容量 %d\n", small, big);
  close(p[0]); close(p[1]);
  return 0;
}

static int block(void) {
  int p[2];
  if (pipe(p) < 0) return 1;
  long total = 256 * 1024;
  pid_t kid = fork();
  if (kid == 0) {                                     /* 写端：一口气写 256 KiB */
    close(p[0]);
    char *buf = calloc(1, 4096);
    double t0 = now();
    long done = 0, stuck = 0;
    while (done < total) {
      ssize_t k = write(p[1], buf, 4096);
      if (k <= 0) break;
      done += k;
      if (stuck == 0 && now() - t0 > 0.05) stuck = done;   /* 第一次明显卡住时写了多少 */
    }
    printf("写端 写完 %ld 字节用了 %.0f 毫秒，卡住的时候已经写进 %ld 字节\n",
           done, (now() - t0) * 1e3, stuck);
    fflush(stdout);
    close(p[1]);
    _exit(0);
  }
  close(p[1]);
  usleep(300000);                                     /* 先晾着，让写端把管道灌满 */
  int pending = 0;
  ioctl(p[0], FIONREAD, &pending);
  printf("读端 晾了 300 毫秒之后管道里有 %d 字节，这时才开始读\n", pending);
  fflush(stdout);
  char buf[4096];
  long got = 0;
  for (ssize_t k; (k = read(p[0], buf, sizeof buf)) > 0; ) got += k;
  printf("读端 一共读到 %ld 字节，再读一次返回 0\n", got);
  close(p[0]);
  int st;
  waitpid(kid, &st, 0);
  return 0;
}

/* 等读端可读，返回 poll 报出来的事件；超时返回 0 */
static int wait_readable(int fd, int ms) {
  struct pollfd pf = { .fd = fd, .events = POLLIN };
  return poll(&pf, 1, ms) > 0 ? pf.revents : 0;
}

static int eof(void) {
  int p[2];
  if (pipe(p) < 0) return 1;
  pid_t kid = fork();                                 /* fork 之后写端有两份副本 */
  if (kid == 0) {
    close(p[0]);
    if (write(p[1], "hi", 2) != 2) _exit(1);
    close(p[1]);                                      /* 子进程关掉自己那一份 */
    _exit(0);
  }
  char buf[8];
  printf("读端 先读到 %zd 字节\n", read(p[0], buf, sizeof buf));
  int st;
  waitpid(kid, &st, 0);
  printf("子进程已经退出，父进程手里还留着写端：poll 等 200 毫秒的结果是 0x%x\n",
         wait_readable(p[0], 200));
  close(p[1]);                                        /* 最后一份写端也关掉 */
  printf("父进程关掉写端之后：poll 结果 0x%x，read 返回 %zd\n",
         wait_readable(p[0], 200), read(p[0], buf, sizeof buf));
  close(p[0]);
  return 0;
}

static int sigpipe(void) {
  int p[2];
  if (pipe(p) < 0) return 1;
  pid_t kid = fork();
  if (kid == 0) {
    close(p[0]);                                      /* 没有人读了 */
    if (write(p[1], "x", 1) != 1) _exit(1);
    _exit(0);
  }
  close(p[0]); close(p[1]);
  int st;
  waitpid(kid, &st, 0);
  printf("读端全部关闭后写：子进程被 %d 号信号终止\n", WIFSIGNALED(st) ? WTERMSIG(st) : 0);

  if (pipe(p) < 0) return 1;
  kid = fork();
  if (kid == 0) {
    signal(SIGPIPE, SIG_IGN);                         /* 把信号挡掉，write 就会返回错误 */
    close(p[0]);
    ssize_t k = write(p[1], "x", 1);
    _exit(k < 0 ? errno : 0);
  }
  close(p[0]); close(p[1]);
  waitpid(kid, &st, 0);
  printf("挡掉这个信号之后再写：write 返回 -1，errno=%d（EPIPE 是 %d）\n",
         WEXITSTATUS(st), EPIPE);
  return 0;
}

int main(int argc, char **argv) {
  if (argc > 1 && strcmp(argv[1], "cap") == 0) return cap();
  if (argc > 1 && strcmp(argv[1], "block") == 0) return block();
  if (argc > 1 && strcmp(argv[1], "eof") == 0) return eof();
  if (argc > 1 && strcmp(argv[1], "sigpipe") == 0) return sigpipe();
  fputs("用法：p5 cap | p5 block | p5 eof | p5 sigpipe\n", stderr);
  return 2;
}
