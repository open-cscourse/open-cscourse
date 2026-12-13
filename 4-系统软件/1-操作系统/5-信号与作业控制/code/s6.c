// 第 6 步：一个支持作业控制的小 shell。只做前台、后台、暂停、继续和前后台切换，
// 重定向与管道不在这里重复。内置命令有 jobs、fg、bg、exit。
#define _GNU_SOURCE
#include <errno.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <termios.h>
#include <unistd.h>
#include <sys/wait.h>

enum { NJOB = 8, NARG = 8, FREE = 0, RUN = 1, STOP = 2 };

typedef struct {
  volatile sig_atomic_t state;                 // 只有这一个字段由处理函数改写
  pid_t pgid;
  int fg;
  char cmd[24];
} Job;

static Job jobs[NJOB];
static volatile sig_atomic_t fg_pgid;          // 当前前台作业的进程组号，没有就是 0
static int shell_tty, shell_pgid;

// 处理函数里只能用安全的输出，下面这三个小函数合起来就是一个最小的安全 printf。
static void out(const char *s) { ssize_t r = write(STDOUT_FILENO, s, strlen(s)); (void)r; }
static void outn(long v) {
  char b[24];
  int i = (int)sizeof b;
  int neg = v < 0;
  unsigned long u = neg ? (unsigned long)(-v) : (unsigned long)v;
  b[--i] = '\0';
  do { b[--i] = (char)('0' + u % 10); u /= 10; } while (u);
  if (neg) b[--i] = '-';
  out(b + i);
}
static void outj(int j, const char *what, long v) {
  out("[");
  outn(j + 1);
  out("] ");
  out(what);
  if (v >= 0) outn(v);
  out("\n");
}

static int find(pid_t pgid) {
  for (int j = 0; j < NJOB; j++)
    if (jobs[j].state != FREE && jobs[j].pgid == pgid) return j;
  return -1;
}

// SIGCHLD 处理函数：一次调用要把所有已经变化的孩子都收干净，因为同种信号不排队。
static void on_chld(int sig) {
  (void)sig;
  int saved = errno;
  for (;;) {
    int st;
    pid_t w = waitpid(-1, &st, WNOHANG | WUNTRACED | WCONTINUED);
    if (w <= 0) break;
    int j = find(w);
    if (j < 0) continue;
    if (WIFSTOPPED(st)) {
      jobs[j].state = STOP;
      outj(j, "stopped sig=", WSTOPSIG(st));
    } else if (WIFCONTINUED(st)) {
      jobs[j].state = RUN;
      outj(j, "continued", -1);
    } else if (WIFSIGNALED(st)) {
      jobs[j].state = FREE;
      outj(j, "killed sig=", WTERMSIG(st));
    } else {
      jobs[j].state = FREE;
      outj(j, "exited ", WEXITSTATUS(st));
    }
    if (jobs[j].state != RUN && jobs[j].pgid == fg_pgid) fg_pgid = 0;
  }
  errno = saved;
}

static void install(int sig, void (*h)(int)) {
  struct sigaction sa;
  memset(&sa, 0, sizeof sa);
  sa.sa_handler = h;
  sigemptyset(&sa.sa_mask);
  sa.sa_flags = SA_RESTART;
  sigaction(sig, &sa, NULL);
}

// 等前台作业让出终端：屏蔽着 SIGCHLD 检查状态，再用 sigsuspend 原子地放行并挂起。
static void wait_fg(const sigset_t *prev) {
  while (fg_pgid) sigsuspend(prev);
  if (tcsetpgrp(shell_tty, shell_pgid) < 0) out("jsh: tcsetpgrp back failed\n");
}

static int split(char *line, char **argv) {
  int n = 0;
  for (char *t = strtok(line, " \t\n"); t && n < NARG - 1; t = strtok(NULL, " \t\n"))
    argv[n++] = t;
  argv[n] = NULL;
  return n;
}

static int inherit;                            // 为了演示 execve 对忽略动作的保留

int main(int argc, char **argv0) {
  inherit = argc > 1 && !strcmp(argv0[1], "-inherit");
  shell_tty = STDIN_FILENO;
  setvbuf(stdout, NULL, _IOLBF, 0);
  install(SIGINT, SIG_IGN);                    // 终端上的 Ctrl-C 与 Ctrl-Z 不应打中 shell 自己
  install(SIGTSTP, SIG_IGN);
  install(SIGTTIN, SIG_IGN);
  install(SIGTTOU, SIG_IGN);                   // 自己调 tcsetpgrp 时才不会被自己停住
  install(SIGCHLD, on_chld);
  setpgid(0, 0);                               // shell 自成一个进程组，并取得终端
  shell_pgid = (int)getpgrp();
  tcsetpgrp(shell_tty, shell_pgid);
  printf("jsh: pid=%d pgid=%d sid=%d\n", (int)getpid(), shell_pgid, (int)getsid(0));

  sigset_t chld, prev;
  sigemptyset(&chld);
  sigaddset(&chld, SIGCHLD);

  char line[256];
  while (printf("jsh$ "), fflush(stdout), fgets(line, sizeof line, stdin)) {
    char *argv[NARG];
    int n = split(line, argv);
    if (n == 0) continue;
    if (!strcmp(argv[0], "exit")) break;

    if (!strcmp(argv[0], "jobs")) {
      sigprocmask(SIG_BLOCK, &chld, &prev);    // 遍历作业表时不许处理函数动它
      for (int j = 0; j < NJOB; j++)
        if (jobs[j].state != FREE)
          printf("[%d] %s pgid=%d %s\n", j + 1, jobs[j].state == RUN ? "running" : "stopped",
                 (int)jobs[j].pgid, jobs[j].cmd);
      sigprocmask(SIG_SETMASK, &prev, NULL);
      continue;
    }

    if (!strcmp(argv[0], "fg") || !strcmp(argv[0], "bg")) {
      int fg = argv[0][0] == 'f';
      int j = n > 1 ? atoi(argv[1]) - 1 : -1;
      if (j < 0 || j >= NJOB || jobs[j].state == FREE) { printf("jsh: no such job\n"); continue; }
      sigprocmask(SIG_BLOCK, &chld, &prev);
      pid_t pg = jobs[j].pgid;
      if (fg) {
        fg_pgid = pg;
        if (tcsetpgrp(shell_tty, pg) < 0) out("jsh: tcsetpgrp failed\n");
      }
      jobs[j].fg = fg;
      if (jobs[j].state == STOP) killpg(pg, SIGCONT);    // 继续信号发给整个进程组
      printf("jsh: %s job %d pgid=%d fgpgrp=%d\n", fg ? "fg" : "bg", j + 1, (int)pg,
             (int)tcgetpgrp(shell_tty));
      fflush(stdout);
      if (fg) wait_fg(&prev);
      sigprocmask(SIG_SETMASK, &prev, NULL);
      continue;
    }

    int bg = !strcmp(argv[n - 1], "&");
    if (bg) argv[--n] = NULL;
    if (n == 0) continue;

    sigprocmask(SIG_BLOCK, &chld, &prev);      // 先屏蔽再 fork，孩子不会在登记之前就结束
    pid_t pid = fork();
    if (pid == 0) {
      setpgid(0, 0);                           // 孩子自成一个进程组，父子都调一次
      if (!bg) tcsetpgrp(shell_tty, getpid()); // 前台作业要拿到终端，父子都调一次
      if (!inherit) {                          // 被 shell 忽略掉的那几种必须在这里恢复默认，
        install(SIGINT, SIG_DFL);              // 因为 execve 只重置已捕获的，不重置被忽略的
        install(SIGTSTP, SIG_DFL);
        install(SIGTTIN, SIG_DFL);
        install(SIGTTOU, SIG_DFL);
      }
      install(SIGCHLD, SIG_DFL);
      sigprocmask(SIG_SETMASK, &prev, NULL);   // 屏蔽字会被继承，进新程序之前要还原
      execvp(argv[0], argv);
      out("jsh: exec failed\n");
      _exit(127);
    }
    setpgid(pid, pid);
    int j = 0;
    while (j < NJOB && jobs[j].state != FREE) j++;
    if (j == NJOB) { killpg(pid, SIGKILL); sigprocmask(SIG_SETMASK, &prev, NULL); continue; }
    jobs[j].pgid = pid;
    jobs[j].fg = !bg;
    snprintf(jobs[j].cmd, sizeof jobs[j].cmd, "%s", argv[0]);
    jobs[j].state = RUN;                       // 登记好了才放行 SIGCHLD
    if (!bg) {
      fg_pgid = pid;
      if (tcsetpgrp(shell_tty, pid) < 0) out("jsh: tcsetpgrp failed\n");
      printf("jsh: started %d pgid=%d fg fgpgrp=%d\n", j + 1, (int)pid,
             (int)tcgetpgrp(shell_tty));
      fflush(stdout);
      wait_fg(&prev);
    } else {
      printf("jsh: started %d pgid=%d bg fgpgrp=%d\n", j + 1, (int)pid,
             (int)tcgetpgrp(shell_tty));
    }
    sigprocmask(SIG_SETMASK, &prev, NULL);
  }
  for (int j = 0; j < NJOB; j++)               // 退出前把还活着的作业带走
    if (jobs[j].state != FREE) { killpg(jobs[j].pgid, SIGCONT); killpg(jobs[j].pgid, SIGKILL); }
  printf("jsh: bye\n");
  return 0;
}
