// 第 5 步：信号送给谁。先用进程组定向发送，再造一个伪终端做出前台与后台的区别：
// 终端产生的 SIGINT 只落到前台进程组，后台进程组读终端反而会被 SIGTTIN 停下来。
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <termios.h>
#include <unistd.h>
#include <sys/ioctl.h>
#include <sys/wait.h>

static void spin(void) { for (;;) pause(); }   // 什么也不做，只等着被打扰

static void group_demo(void) {
  printf("step5 pid=%d pgid=%d sid=%d\n", (int)getpid(), (int)getpgrp(), (int)getsid(0));
  pid_t a = fork();                            // 甲留在本进程组
  if (a == 0) spin();
  pid_t b = fork();                            // 乙自成一个进程组
  if (b == 0) { setpgid(0, 0); spin(); }
  setpgid(b, b);                               // 父子两边都调一次，谁先跑都不出错
  pid_t c = fork();                            // 丙跟着乙
  if (c == 0) { setpgid(0, b); spin(); }
  setpgid(c, b);
  usleep(100000);
  printf("step5 a=%d b=%d c=%d bpgid=%d cpgid=%d\n", (int)a, (int)b, (int)c,
         (int)getpgid(b), (int)getpgid(c));
  kill(-b, SIGTERM);                           // 一发打中整个进程组
  int st, dead = 0;
  for (int i = 0; i < 2; i++) {
    pid_t w = waitpid(-1, &st, 0);
    if (w > 0 && WIFSIGNALED(st)) dead++;
  }
  printf("step5 killpg=%d alive_a=%d\n", dead, kill(a, 0) == 0);
  kill(a, SIGKILL);
  waitpid(a, &st, 0);
}

// 在伪终端里起一个会话，里面放一个前台进程组和一个后台进程组。
static void tty_demo(void) {
  int m = posix_openpt(O_RDWR | O_NOCTTY);
  if (m < 0 || grantpt(m) || unlockpt(m)) { perror("openpt"); exit(1); }
  const char *name = ptsname(m);
  printf("step5 pty=%s\n", name);

  int sync[2];
  if (pipe(sync)) exit(1);
  pid_t leader = fork();
  if (leader == 0) {                           // 这个孩子当会话首进程，伪终端成为它的控制终端
    close(sync[0]);
    setsid();
    int s = open(name, O_RDWR);
    if (s < 0) _exit(1);
    if (ioctl(s, TIOCSCTTY, 0) < 0) _exit(1);
    dup2(s, 0), dup2(s, 1), dup2(s, 2);
    pid_t fg = fork();                         // 前台进程组
    if (fg == 0) { setpgid(0, 0); spin(); }
    setpgid(fg, fg);
    pid_t bg = fork();                         // 后台进程组，它会去读终端
    if (bg == 0) {
      setpgid(0, 0);
      char buf[8];
      ssize_t n = read(0, buf, 1);             // 后台读终端：默认会被 SIGTTIN 停住
      _exit(n == 1 ? 0 : 3);
    }
    setpgid(bg, bg);
    tcsetpgrp(s, fg);                          // 把终端交给前台那一组
    usleep(150000);
    char line[64];
    int k = snprintf(line, sizeof line, "%d %d %d\n", (int)getpid(), (int)fg, (int)bg);
    if (write(sync[1], line, (size_t)k) != k) _exit(1);
    for (;;) {                                 // 等这两个孩子各自的结局
      int st;
      pid_t w = waitpid(-1, &st, WUNTRACED);
      if (w < 0) break;
      k = snprintf(line, sizeof line, "%d %s %d\n", (int)w,
                   WIFSIGNALED(st) ? "sig" : WIFSTOPPED(st) ? "stop" : "exit",
                   WIFSIGNALED(st) ? WTERMSIG(st) : WIFSTOPPED(st) ? WSTOPSIG(st)
                                                                  : WEXITSTATUS(st));
      if (write(sync[1], line, (size_t)k) != k) break;
    }
    _exit(0);
  }
  close(sync[1]);

  int fgpid, bgpid, lead;
  FILE *f = fdopen(sync[0], "r");
  if (!f || fscanf(f, "%d %d %d", &lead, &fgpid, &bgpid) != 3) exit(1);
  printf("step5 leader=%d fg=%d bg=%d fgpgrp=%d\n", lead, fgpid, bgpid, (int)tcgetpgrp(m));

  struct termios tio;                          // 终端上的 INTR 字符是哪一个
  tcgetattr(m, &tio);
  char intr = (char)tio.c_cc[VINTR];
  printf("step5 intr=0x%02x isig=%d\n", (unsigned char)intr, (tio.c_lflag & ISIG) != 0);
  if (write(m, &intr, 1) != 1) exit(1);        // 相当于在终端上按一次 Ctrl-C

  for (int i = 0; i < 2; i++) {                // 两条结局：谁被打中、谁被停下
    int who, val;
    char kind[8];
    if (fscanf(f, "%d %7s %d", &who, kind, &val) != 3) break;
    printf("step5 %s %s=%d\n", who == fgpid ? "fg" : who == bgpid ? "bg" : "?", kind, val);
  }
  kill(lead, SIGKILL);
  kill(-bgpid, SIGKILL);
  int st;
  waitpid(leader, &st, 0);
  fclose(f);
  close(m);
}

int main(int argc, char **argv) {
  if (argc > 1 && !strcmp(argv[1], "tty")) tty_demo();
  else group_demo();
  return 0;
}
