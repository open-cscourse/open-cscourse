/* 第 0 步：进程在内核里到底是什么。
 * 不带参数运行时，它先把自己在 /proc 下的那一份记账读出来，再启动第二份自己作对照，
 * 比较两份实例各一份的东西与共享的东西。带 twin 参数运行时它就是那第二份。 */
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <fcntl.h>
#include <dirent.h>
#include <sys/wait.h>

/* 从 /proc/<pid>/status 里取出以 key 开头的那一行，去掉键名只留值 */
static void line_of(const char *pid, const char *key, char *out, size_t cap) {
  char path[64], line[256];
  snprintf(path, sizeof path, "/proc/%s/status", pid);
  FILE *f = fopen(path, "r");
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

/* 从 /proc/<pid>/<file> 里取出以 key 开头的那一行的第一个数字，单位是 KiB */
static long field(const char *pid, const char *file, const char *key) {
  char path[64], line[256];
  snprintf(path, sizeof path, "/proc/%s/%s", pid, file);
  FILE *f = fopen(path, "r");
  if (!f) return -1;
  long v = -1;
  size_t n = strlen(key);
  while (fgets(line, sizeof line, f))
    if (strncmp(line, key, n) == 0) { v = strtol(line + n + 1, NULL, 10); break; }
  fclose(f);
  return v;
}

/* 数一数地址空间里有多少段映射，顺便把可执行文件自己的那几段打出来 */
static int dump_maps(const char *self, int verbose) {
  FILE *f = fopen("/proc/self/maps", "r");
  char line[512];
  int n = 0;
  while (fgets(line, sizeof line, f)) {
    n++;
    char *p = strstr(line, self);
    if (verbose && (p || strstr(line, "[heap]") || strstr(line, "[stack]"))) {
      char *nl = strchr(line, '\n');
      if (nl) *nl = 0;
      printf("  映射 %s\n", line);
    }
  }
  fclose(f);
  return n;
}

static void dump_fds(void) {
  DIR *d = opendir("/proc/self/fd");
  struct dirent *e;
  while ((e = readdir(d))) {
    if (e->d_name[0] == '.') continue;
    char path[300], target[256];
    snprintf(path, sizeof path, "/proc/self/fd/%s", e->d_name);
    ssize_t k = readlink(path, target, sizeof target - 1);
    if (k < 0) continue;
    target[k] = 0;
    printf("  描述符 %s 指向 %s\n", e->d_name, target);
  }
  closedir(d);
}

/* 顺着 /proc/<pid>/stat 的第四个字段一路往上走，直到 1 号进程 */
static void ancestors(pid_t pid) {
  for (int depth = 0; pid > 0 && depth < 16; depth++) {
    char path[64], buf[1024];
    snprintf(path, sizeof path, "/proc/%d/stat", (int)pid);
    FILE *f = fopen(path, "r");
    if (!f) break;
    char *got = fgets(buf, sizeof buf, f);
    fclose(f);
    if (!got) break;
    char *lp = strchr(buf, '('), *rp = strrchr(buf, ')');
    if (!lp || !rp) break;
    *rp = 0;
    pid_t parent = 0;
    sscanf(rp + 2, "%*c %d", &parent);                /* 状态字母之后就是父进程号 */
    printf("%*s%d %s\n", depth * 2, "", (int)pid, lp + 1);
    pid = parent;
  }
}

int main(int argc, char **argv) {
  char me[16];
  snprintf(me, sizeof me, "%d", (int)getpid());

  if (argc > 1 && strcmp(argv[1], "twin") == 0) {   /* 第二份实例：报个到就等着被读 */
    printf("第二份实例 进程号 %s 父进程号 %d\n", me, (int)getppid());
    fflush(stdout);
    char c;
    if (read(0, &c, 1) < 0) return 1;               /* 等父进程读完 /proc 再退出 */
    return 0;
  }

  char state[32], threads[32];
  line_of(me, "State:", state, sizeof state);
  line_of(me, "Threads:", threads, sizeof threads);
  printf("进程号 %s，父进程号 %d，可执行文件 %s\n", me, (int)getppid(), argv[0]);
  printf("状态 %s，线程数 %s，常驻内存 %ld KiB，地址空间 %ld KiB\n", state, threads,
         field(me, "status", "VmRSS:"), field(me, "status", "VmSize:"));
  const char *base = strrchr(argv[0], '/');
  base = base ? base + 1 : argv[0];
  printf("地址空间共 %d 段映射，其中可执行文件自己的几段和堆栈是：\n", dump_maps(base, 0));
  dump_maps(base, 1);
  puts("打开的文件：");
  dump_fds();
  puts("从自己往上数的祖先：");
  ancestors(getpid());

  /* 同一个程序跑两份：哪些东西各一份，哪些共享 */
  int pfd[2];
  if (pipe(pfd) < 0) return 1;
  pid_t kid = fork();
  if (kid == 0) {
    dup2(pfd[0], 0);
    close(pfd[0]); close(pfd[1]);
    execl(argv[0], argv[0], "twin", (char *)NULL);
    _exit(127);
  }
  close(pfd[0]);
  char buf[16];
  snprintf(buf, sizeof buf, "%d", (int)kid);
  usleep(100000);                                   /* 等第二份实例把自己装载完 */
  long rss[2], pss[2], shared[2];
  const char *who[2] = { me, buf };
  for (int i = 0; i < 2; i++) {
    rss[i] = field(who[i], "smaps_rollup", "Rss:");
    pss[i] = field(who[i], "smaps_rollup", "Pss:");
    shared[i] = field(who[i], "smaps_rollup", "Shared_Clean:");
  }
  printf("两份实例 进程号 %s 和 %s 各不相同\n", who[0], who[1]);
  for (int i = 0; i < 2; i++)
    printf("  %s 常驻 %ld KiB，按份额摊 %ld KiB，其中与别人共享的干净页 %ld KiB\n",
           who[i], rss[i], pss[i], shared[i]);
  close(pfd[1]);                                    /* 关掉写端，第二份实例读到文件结束 */
  int st;
  waitpid(kid, &st, 0);
  return 0;
}
