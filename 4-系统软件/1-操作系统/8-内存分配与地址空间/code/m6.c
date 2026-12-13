// 第 6 步：内存耗尽的时候。先看过量提交（申请远超物理内存仍然成功），
// 再在一个有内存上限的控制组里安全地把内存真的写满，看内核怎么收场。
// 用法：./m6 commit [倍数]；./m6 oom [MiB]（要 root 才建得了控制组）；./m6 rlimit [MiB]。
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <fcntl.h>
#include <errno.h>
#include <sys/mman.h>
#include <sys/resource.h>
#include <sys/stat.h>
#include <sys/wait.h>

static long meminfo_kb(const char *key) {
  FILE *f = fopen("/proc/meminfo", "r");
  char line[256];
  long v = -1;
  while (fgets(line, sizeof line, f))
    if (strncmp(line, key, strlen(key)) == 0) { sscanf(line + strlen(key), " %ld", &v); break; }
  fclose(f);
  return v;
}

static long sysctl_long(const char *path) {
  FILE *f = fopen(path, "r");
  long v = -1;
  if (!f) return -1;
  if (fscanf(f, "%ld", &v) != 1) v = -1;
  fclose(f);
  return v;
}

static long status_kb(const char *key) {
  FILE *f = fopen("/proc/self/status", "r");
  char line[256];
  long v = -1;
  while (fgets(line, sizeof line, f))
    if (strncmp(line, key, strlen(key)) == 0) { sscanf(line + strlen(key), " %ld", &v); break; }
  fclose(f);
  return v;
}

static int cmd_commit(long times) {
  long mem = meminfo_kb("MemTotal:"), swap = meminfo_kb("SwapTotal:");
  long huge = meminfo_kb("Hugetlb:"), limit = meminfo_kb("CommitLimit:");
  long mode = sysctl_long("/proc/sys/vm/overcommit_memory");
  long ratio = sysctl_long("/proc/sys/vm/overcommit_ratio");
  long predicted = (mem - huge) * ratio / 100 + swap;
  printf("overcommit_memory=%ld overcommit_ratio=%ld MemTotal=%ldK SwapTotal=%ldK\n", mode, ratio,
         mem, swap);
  printf("CommitLimit=%ldK，按 (MemTotal-Hugetlb)*ratio/100+SwapTotal 算出来是 %ldK，%s\n", limit,
         predicted, limit == predicted ? "对得上" : "对不上");

  long n = times * (mem / 1024) * 1024L * 1024L;   // 要物理内存的 times 倍
  long c0 = meminfo_kb("Committed_AS:");
  char *p = mmap(NULL, (size_t)n, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
  if (p == MAP_FAILED) {
    printf("申请 %ldGiB 失败：%s\n", n >> 30, strerror(errno));
    return 1;
  }
  long c1 = meminfo_kb("Committed_AS:"), rss1 = status_kb("VmRSS:");
  p[0] = 1, p[n - 1] = 1;                          // 只碰首尾两页
  long rss2 = status_kb("VmRSS:");
  munmap(p, (size_t)n);
  long c2 = meminfo_kb("Committed_AS:");

  // MAP_NORESERVE 的映射不记进 Committed_AS：mm/mmap.c 的 accountable_mapping
  // 只把“可写、私有、没有 NORESERVE”的映射算作要记账的。
  long c3 = meminfo_kb("Committed_AS:");
  char *q = mmap(NULL, (size_t)n, PROT_READ | PROT_WRITE,
                 MAP_PRIVATE | MAP_ANONYMOUS | MAP_NORESERVE, -1, 0);
  long c4 = meminfo_kb("Committed_AS:");
  if (q != MAP_FAILED) munmap(q, (size_t)n);
  printf("要到 %ldGiB，是物理内存的 %ld 倍，常驻内存只有 %ldK，碰过首尾两页之后 %ldK\n", n >> 30,
         times, rss1, rss2);
  printf("committed=%ldK->%ldK（涨了 %ldGiB），munmap 之后回到 %ldK；"
         "同样大的 MAP_NORESERVE 映射只让它涨了 %ldK\n", c0, c1, (c1 - c0) / 1048576, c2, c4 - c3);
  printf("commit_formula=%s reserve_gib=%ld rss_delta=%ldK commit_delta_gib=%ld"
         " noreserve_delta_gib=%ld\n", limit == predicted ? "ok" : "bad", n >> 30, rss1 - 0,
         (c1 - c0) / 1048576, (c4 - c3) / 1048576);
  return 0;
}

static int write_file(const char *path, const char *val) {
  int fd = open(path, O_WRONLY);
  if (fd < 0) return -1;
  ssize_t k = write(fd, val, strlen(val));
  close(fd);
  return k == (ssize_t)strlen(val) ? 0 : -1;
}

static long cg_event(const char *dir, const char *key) {
  char path[512];
  snprintf(path, sizeof path, "%s/memory.events", dir);
  FILE *f = fopen(path, "r");
  char line[128];
  long v = -1;
  if (!f) return -1;
  while (fgets(line, sizeof line, f))
    if (strncmp(line, key, strlen(key)) == 0) sscanf(line + strlen(key), " %ld", &v);
  fclose(f);
  return v;
}

// 在一个 memory.max 设死的控制组里把内存真的写满。被杀掉的只有这个子进程，
// 整台机器不受影响，这也是容器限额的做法（见“虚拟化与容器”小节）。
static int cmd_oom(long cap_mib) {
  const char *dir = "/sys/fs/cgroup/m6-oom";
  char buf[64];
  if (mkdir(dir, 0755) && errno != EEXIST) {
    printf("建不了控制组（%s），这一步要 root\noom killed=skip\n", strerror(errno));
    return 0;
  }
  snprintf(buf, sizeof buf, "%ldM", cap_mib);
  char path[512];
  snprintf(path, sizeof path, "%s/memory.max", dir);
  if (write_file(path, buf)) { printf("写不了 memory.max\noom killed=skip\n"); return 0; }
  snprintf(path, sizeof path, "%s/memory.swap.max", dir);
  write_file(path, "0");
  long before = cg_event(dir, "oom_kill");

  int fd[2];
  if (pipe(fd)) return 1;
  fflush(stdout);
  pid_t pid = fork();
  if (pid == 0) {
    close(fd[1]);
    char go;
    if (read(fd[0], &go, 1) != 1) _exit(2);        // 等父进程把自己放进控制组
    long step = 4 << 20, got = 0;
    for (;;) {                                     // 一次要 4 MiB 并逐页写满
      char *p = mmap(NULL, (size_t)step, PROT_READ | PROT_WRITE,
                     MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
      if (p == MAP_FAILED) _exit(3);
      for (long i = 0; i < step; i += 4096) p[i] = 1;
      got += step;
      if (got > (cap_mib << 20) * 8) _exit(4);     // 真的没被杀就自己退出，不然会一直跑
    }
  }
  close(fd[0]);
  snprintf(path, sizeof path, "%s/cgroup.procs", dir);
  snprintf(buf, sizeof buf, "%d", (int)pid);
  int moved = write_file(path, buf) == 0;
  if (write(fd[1], "g", 1) != 1) return 1;
  close(fd[1]);
  int st = 0;
  waitpid(pid, &st, 0);
  long after = cg_event(dir, "oom_kill"), peak = -1;
  snprintf(path, sizeof path, "%s/memory.peak", dir);
  FILE *f = fopen(path, "r");
  if (f) { if (fscanf(f, "%ld", &peak) != 1) peak = -1; fclose(f); }
  rmdir(dir);
  printf("控制组上限 %ldMiB，子进程%s，信号 %d，峰值用量 %ldMiB，oom_kill 计数 %ld -> %ld\n",
         cap_mib, WIFSIGNALED(st) ? "被杀掉了" : "自己退出了", WIFSIGNALED(st) ? WTERMSIG(st) : 0,
         peak < 0 ? -1 : peak >> 20, before, after);
  printf("oom moved=%d signal=%d oom_kill=%ld cap=%ldMiB\n", moved,
         WIFSIGNALED(st) ? WTERMSIG(st) : 0, after - before, cap_mib);
  return 0;
}

// 不用控制组也能安全地看到“要不到”的那一面：把子进程的地址空间上限设死，
// 它的 malloc 会老老实实返回空指针，而不是等到写的时候才出事。
static int cmd_rlimit(long cap_mib) {
  fflush(stdout);
  pid_t pid = fork();
  if (pid == 0) {
    struct rlimit rl = { (rlim_t)cap_mib << 20, (rlim_t)cap_mib << 20 };
    setrlimit(RLIMIT_AS, &rl);
    long ok = 0;
    void *p;
    while ((p = malloc(16 << 20)) != NULL) { memset(p, 1, 4096); ok += 16; }
    printf("地址空间上限 %ldMiB，连着要到第 %ldMiB 就返回空指针，errno=%d（%s）\n", cap_mib, ok,
           errno, strerror(errno));
    printf("rlimit cap=%ldMiB got=%ldMiB errno=%d\n", cap_mib, ok, errno);
    fflush(stdout);
    _exit(0);
  }
  int st = 0;
  waitpid(pid, &st, 0);
  return WIFEXITED(st) ? WEXITSTATUS(st) : 1;
}

int main(int argc, char **argv) {
  const char *cmd = argc > 1 ? argv[1] : "commit";
  if (strcmp(cmd, "commit") == 0) return cmd_commit(argc > 2 ? atol(argv[2]) : 4);
  if (strcmp(cmd, "oom") == 0) return cmd_oom(argc > 2 ? atol(argv[2]) : 64);
  if (strcmp(cmd, "rlimit") == 0) return cmd_rlimit(argc > 2 ? atol(argv[2]) : 256);
  return 1;
}
