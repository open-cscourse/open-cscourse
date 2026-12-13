/* 第 2 步：execve 把地址空间整个换掉，而内核里的那一套记账留着。
 * 同一个可执行文件被用两次：不带参数运行时它布置现场再 execve 自己，
 * 带 after 参数运行时它就是换上来的新程序，逐项检查哪些属性活了下来。
 * 带 args 参数运行时量的是另一件事：execve 能往新程序的初始栈上放多少参数。 */
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <fcntl.h>
#include <signal.h>
#include <sys/wait.h>
#include <sys/resource.h>
#include <errno.h>

static int global = 7;

static void on_usr1(int sig) { (void)sig; }

static void line_of(const char *key, char *out, size_t cap) {
  FILE *f = fopen("/proc/self/status", "r");
  char line[256];
  size_t n = strlen(key);
  snprintf(out, cap, "?");
  while (f && fgets(line, sizeof line, f))
    if (strncmp(line, key, n) == 0) {
      char *p = line + n;
      while (*p == ' ' || *p == '\t') p++;
      char *nl = strchr(p, '\n');
      if (nl) *nl = 0;
      snprintf(out, cap, "%s", p);
      break;
    }
  if (f) fclose(f);
}

static int maps_count(void) {
  FILE *f = fopen("/proc/self/maps", "r");
  char line[512];
  int n = 0;
  while (fgets(line, sizeof line, f)) n++;
  fclose(f);
  return n;
}

static void report(const char *tag, int plain, int cloexec) {
  char cwd[256], cgt[32], ign[32];
  if (!getcwd(cwd, sizeof cwd)) snprintf(cwd, sizeof cwd, "?");
  line_of("SigCgt:", cgt, sizeof cgt);
  line_of("SigIgn:", ign, sizeof ign);
  printf("%s 进程号 %d 父进程号 %d 工作目录 %s\n", tag, (int)getpid(), (int)getppid(), cwd);
  printf("%s 描述符 %d %s，描述符 %d %s\n", tag,
         plain, fcntl(plain, F_GETFD) == -1 ? "已关闭" : "还开着",
         cloexec, fcntl(cloexec, F_GETFD) == -1 ? "已关闭" : "还开着");
  printf("%s 捕获的信号 %s，忽略的信号 %s\n", tag, cgt, ign);
  char rss[32];
  line_of("VmRSS:", rss, sizeof rss);
  printf("%s global=%d 在 %p，%d 段映射，常驻 %s\n", tag, global, (void *)&global,
         maps_count(), rss);
}

/* 二分找出 execve 还肯接受的最大参数个数，每个参数都是 64 个字符加一个结尾的零 */
static int args_limit(void) {
  struct rlimit rl;
  getrlimit(RLIMIT_STACK, &rl);
  printf("ARG_MAX = %ld，栈的软限制 %ld，它的四分之一 %ld\n",
         sysconf(_SC_ARG_MAX), (long)rl.rlim_cur, (long)rl.rlim_cur / 4);
  long lo = 1, hi = 400000;
  while (lo < hi) {
    long mid = (lo + hi + 1) / 2;
    char **av = calloc(mid + 2, sizeof(char *));
    av[0] = (char *)"/bin/true";
    for (long i = 1; i <= mid; i++)
      av[i] = (char *)"0123456789012345678901234567890123456789012345678901234567890123";
    pid_t kid = fork();
    if (kid == 0) { execve(av[0], av, environ); _exit(errno == E2BIG ? 7 : 8); }
    int st;
    waitpid(kid, &st, 0);
    if (WEXITSTATUS(st) == 0) lo = mid; else hi = mid - 1;
    free(av);
  }
  printf("最多放得下 %ld 个参数，字符串占 %ld 字节，指针数组占 %ld 字节，合计 %ld 字节\n",
         lo, lo * 65, (lo + 2) * 8, lo * 65 + (lo + 2) * 8);
  return 0;
}

int main(int argc, char **argv) {
  int plain = 10, cloexec = 11;
  if (argc > 1 && strcmp(argv[1], "args") == 0) return args_limit();
  if (argc > 1 && strcmp(argv[1], "after") == 0) {    /* 换上来的新程序 */
    report("换之后", plain, cloexec);
    return 0;
  }

  char *path = realpath(argv[0], NULL);               /* 换工作目录之前先把自己的路径问出来 */
  if (!path) return 1;
  if (chdir("/tmp") != 0) return 1;
  /* 两个描述符指定好号码：一个普通的，一个带 close-on-exec 标志 */
  int a = open("/etc/hostname", O_RDONLY);
  int b = open("/etc/hostname", O_RDONLY | O_CLOEXEC);
  if (a < 0 || b < 0) return 1;
  if (dup2(a, plain) < 0 || dup3(b, cloexec, O_CLOEXEC) < 0) return 1;
  close(a); close(b);
  signal(SIGUSR1, on_usr1);                           /* 捕获 */
  signal(SIGUSR2, SIG_IGN);                           /* 忽略 */
  global = 99;
  static volatile char *heap;                         /* 占一块堆，换之后应当消失 */
  heap = malloc(64 * 1024 * 1024);
  if (!heap) return 1;
  for (long i = 0; i < 64 * 1024 * 1024; i += 4096) heap[i] = 1;
  report("换之前", plain, cloexec);
  fflush(stdout);

  char *av[] = { path, (char *)"after", NULL };
  execve(path, av, environ);                          /* 成功就不会返回 */
  perror("execve");
  return 127;
}
