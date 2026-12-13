/* 第 4 步：本机没有 strace，自己写一个只会数数的。用 ptrace 让子进程在
   每次进出内核时停下，读出它放在 orig_rax 里的系统调用号。
   名字表直接从内核头文件里读，顺便数一数这台机器一共认得多少个系统调用号。
   用法：m4 程序 [参数...] */
#define _GNU_SOURCE
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <sys/ptrace.h>
#include <sys/reg.h>
#include <sys/wait.h>

#define HDR "/usr/include/x86_64-linux-gnu/asm/unistd_64.h"
#define MAXN 1024

static char *name[MAXN];
static long cnt[MAXN];

static int load_names(void) {              /* 从头文件里读出号码到名字的对照表 */
  FILE *f = fopen(HDR, "r");
  char line[256];
  int n = 0, hi = -1;
  if (!f) return -1;
  while (fgets(line, sizeof line, f)) {
    char nm[128];
    int nr;
    if (sscanf(line, "#define __NR_%127s %d", nm, &nr) != 2) continue;
    if (nr < 0 || nr >= MAXN) continue;
    name[nr] = strdup(nm);
    n++;
    if (nr > hi) hi = nr;
  }
  fclose(f);
  printf("头文件里定义了 %d 个系统调用号，最大的一个是 %d(%s)\n", n, hi, name[hi]);
  return n;
}

int main(int argc, char **argv) {
  if (load_names() < 0 || argc < 2) return 1;
  fflush(NULL);
  pid_t kid = fork();
  if (kid == 0) {
    ptrace(PTRACE_TRACEME, 0, 0, 0);
    raise(SIGSTOP);                        /* 停在这里，等父进程把选项设好 */
    execvp(argv[1], argv + 1);
    _exit(127);
  }
  int st;
  waitpid(kid, &st, 0);
  /* TRACESYSGOOD 让系统调用引起的停顿带上 0x80，才分得清它和真正的 SIGTRAP */
  ptrace(PTRACE_SETOPTIONS, kid, 0, PTRACE_O_EXITKILL | PTRACE_O_TRACESYSGOOD);
  long total = 0;
  int entering = 1;
  for (;;) {
    if (ptrace(PTRACE_SYSCALL, kid, 0, 0) < 0) break;
    if (waitpid(kid, &st, 0) < 0) break;
    if (WIFEXITED(st) || WIFSIGNALED(st)) break;
    if (!(WIFSTOPPED(st) && WSTOPSIG(st) == (SIGTRAP | 0x80))) continue;
    if (entering) {                        /* 只在进内核的那一次记账 */
      long nr = ptrace(PTRACE_PEEKUSER, kid, sizeof(long) * ORIG_RAX, 0);
      if (nr >= 0 && nr < MAXN) cnt[nr]++;
      total++;
    }
    entering = !entering;
  }
  int kinds = 0;
  for (int i = 0; i < MAXN; i++) if (cnt[i]) kinds++;
  printf("%s 一共执行了 %ld 次系统调用，用到其中 %d 种\n", argv[1], total, kinds);
  for (int i = 0; i < MAXN; i++)
    if (cnt[i]) printf("  %3d %-16s %ld 次\n", i, name[i] ? name[i] : "?", cnt[i]);
  return 0;
}
