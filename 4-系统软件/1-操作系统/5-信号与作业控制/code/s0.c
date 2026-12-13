// 第 0 步：打扰长什么样。每个实验在一个子进程里犯一次错或者收一次信号，
// 父进程用 waitpid 取回它的终止方式，打印内核给出的编码。
#define _GNU_SOURCE
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <fcntl.h>
#include <sys/wait.h>
#include <sys/resource.h>
#include <errno.h>

static void report(const char *name, int st) {
  if (WIFEXITED(st))
    printf("%-6s exited=%d shell=%d\n", name, WEXITSTATUS(st), WEXITSTATUS(st));
  else if (WIFSIGNALED(st))
    printf("%-6s signaled=%d(%s) core=%d shell=%d\n", name, WTERMSIG(st),
           sigabbrev_np(WTERMSIG(st)), WCOREDUMP(st) != 0, 128 + WTERMSIG(st));
  else if (WIFSTOPPED(st))
    printf("%-6s stopped=%d(%s)\n", name, WSTOPSIG(st), sigabbrev_np(WSTOPSIG(st)));
  else if (WIFCONTINUED(st))
    printf("%-6s continued\n", name);
}

static volatile int sink;                      // 防止编译器把下面几个错误动作优化掉
static int zero = 0;

static void child(const char *what) {
  struct rlimit rl = { 1024 * 1024, 1024 * 1024 };       // 默认 core 上限是 0，先放开才看得见转储
  setrlimit(RLIMIT_CORE, &rl);
  if (!strcmp(what, "term")) raise(SIGTERM);
  if (!strcmp(what, "core")) raise(SIGQUIT);
  if (!strcmp(what, "ign")) { raise(SIGCHLD); raise(SIGURG); _exit(0); }
  if (!strcmp(what, "stop")) { raise(SIGSTOP); _exit(0); }
  if (!strcmp(what, "fpe")) sink = 1 / zero;
  if (!strcmp(what, "segv")) *(volatile int *)0x10 = 1;
  if (!strcmp(what, "ill")) __builtin_trap();
  if (!strcmp(what, "ignsegv")) {              // 把越界访问的信号忽略掉，错误就不见了吗
    signal(SIGSEGV, SIG_IGN);
    *(volatile int *)0x10 = 1;
  }
  if (!strcmp(what, "pipe")) {
    int fd[2];
    if (pipe(fd)) _exit(99);
    close(fd[0]);
    sink = (int)write(fd[1], "x", 1);
  }
  _exit(0);
}

int main(void) {
  const char *cases[] = { "term", "core", "ign", "fpe", "segv", "ill", "ignsegv", "pipe" };
  if (chdir("/tmp")) return 1;                 // core 文件不落在代码目录里
  for (size_t i = 0; i < sizeof cases / sizeof *cases; i++) {
    pid_t p = fork();
    if (p == 0) child(cases[i]);
    int st;
    waitpid(p, &st, 0);
    report(cases[i], st);
    if (WIFSIGNALED(st) && WCOREDUMP(st)) {    // 把刚才那个转储文件删掉
      char path[64];
      snprintf(path, sizeof path, "core.%d", (int)p);
      if (unlink(path) < 0) unlink("core");
    }
  }
  pid_t p = fork();                            // 暂停与继续要用 WUNTRACED 和 WCONTINUED 才看得见
  if (p == 0) child("stop");
  int st;
  waitpid(p, &st, WUNTRACED);
  report("stop", st);
  kill(p, SIGCONT);
  waitpid(p, &st, WCONTINUED);
  report("cont", st);
  waitpid(p, &st, 0);
  report("after", st);
  struct sigaction sa;                         // SIGKILL 与 SIGSTOP 连动都不许动
  memset(&sa, 0, sizeof sa);
  sa.sa_handler = SIG_IGN;
  int r1 = sigaction(SIGKILL, &sa, NULL), e1 = errno;
  int r2 = sigaction(SIGSTOP, &sa, NULL), e2 = errno;
  sigset_t m;                                  // 屏蔽字里也装不进它们
  sigemptyset(&m);
  sigaddset(&m, SIGKILL);
  sigaddset(&m, SIGSTOP);
  sigprocmask(SIG_BLOCK, &m, NULL);
  sigset_t cur;
  sigprocmask(SIG_BLOCK, NULL, &cur);
  printf("kill9 r=%d errno=%d stop r=%d errno=%d blocked_kill=%d blocked_stop=%d\n",
         r1, e1, r2, e2, sigismember(&cur, SIGKILL), sigismember(&cur, SIGSTOP));
  printf("nsig=%d sigrtmin=%d sigrtmax=%d sigatomic=%zu\n",
         NSIG, SIGRTMIN, SIGRTMAX, sizeof(sig_atomic_t));
  return 0;
}
