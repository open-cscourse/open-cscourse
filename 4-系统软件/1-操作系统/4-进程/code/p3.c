/* 第 3 步：等它结束。退出状态的编码、僵尸与孤儿。
 * 用法：p3 status   让子进程以各种方式结束，打印 wait 取回的那个整数和各个宏的判断
 *      p3 zombie   子进程退出而父进程不回收，看它在 /proc 下是什么样子
 *      p3 orphan   父进程先死，看孙子进程被谁收养 */
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <signal.h>
#include <sys/wait.h>
#include <sys/resource.h>

/* /proc/<pid>/stat 的第三个字段是单字母的状态，Z 表示僵死 */
static char proc_state(pid_t pid) {
  char path[64], buf[512];
  snprintf(path, sizeof path, "/proc/%d/stat", (int)pid);
  FILE *f = fopen(path, "r");
  if (!f) return '?';
  char *s = fgets(buf, sizeof buf, f);
  fclose(f);
  if (!s) return '?';
  char *p = strrchr(buf, ')');                        /* 进程名里可以有空格，从右边找 */
  return p && p[1] && p[2] ? p[2] : '?';
}

static void one(const char *how, void (*die)(void)) {
  pid_t kid = fork();
  if (kid == 0) { die(); _exit(0); }
  int st = 0;
  waitpid(kid, &st, 0);
  printf("%s：wait 取回 0x%04x", how, st);
  if (WIFEXITED(st)) printf("，正常退出，退出码 %d", WEXITSTATUS(st));
  if (WIFSIGNALED(st)) printf("，被 %d 号信号终止，core %d", WTERMSIG(st), WCOREDUMP(st) ? 1 : 0);
  putchar('\n');
}

static void die_0(void) { _exit(0); }
static void die_42(void) { _exit(42); }
static void die_neg1(void) { _exit(-1); }
static void die_258(void) { _exit(258); }
static void die_kill(void) { raise(SIGKILL); }
static void die_segv(void) { *(volatile char *)0x10 = 1; }

static int status_cases(void) {
  struct rlimit rl = { 0, 0 };
  setrlimit(RLIMIT_CORE, &rl);                        /* 不要留下核心转储文件 */
  one("_exit(0)", die_0);
  one("_exit(42)", die_42);
  one("_exit(-1)", die_neg1);
  one("_exit(258)", die_258);
  one("自己给自己发 SIGKILL", die_kill);
  one("写一个没有映射的地址", die_segv);
  return 0;
}

static int zombie(void) {
  pid_t kid = fork();
  if (kid == 0) _exit(3);
  usleep(50000);
  printf("不回收：子进程 %d 的状态是 %c，父进程看到的子进程数 1\n", (int)kid, proc_state(kid));
  int st;
  waitpid(kid, &st, 0);
  printf("回收之后：/proc/%d 的状态是 %c，退出码 %d\n",
         (int)kid, proc_state(kid), WEXITSTATUS(st));
  /* 没有孩子可等的时候 wait 返回 -1 */
  printf("再等一次：wait 返回 %d\n", (int)waitpid(-1, &st, 0));
  return 0;
}

static int orphan(void) {
  pid_t kid = fork();
  if (kid == 0) {
    pid_t grand = fork();
    if (grand == 0) {
      printf("孙子进程 %d 的父进程原本是 %d\n", (int)getpid(), (int)getppid());
      fflush(stdout);
      usleep(200000);                                 /* 等父进程先死 */
      printf("孙子进程 %d 的父进程现在是 %d\n", (int)getpid(), (int)getppid());
      fflush(stdout);
      _exit(0);
    }
    _exit(0);                                         /* 中间那个进程立刻退出 */
  }
  int st;
  waitpid(kid, &st, 0);
  usleep(400000);
  return 0;
}

int main(int argc, char **argv) {
  if (argc > 1 && strcmp(argv[1], "status") == 0) return status_cases();
  if (argc > 1 && strcmp(argv[1], "zombie") == 0) return zombie();
  if (argc > 1 && strcmp(argv[1], "orphan") == 0) return orphan();
  fputs("用法：p3 status | p3 zombie | p3 orphan\n", stderr);
  return 2;
}
