/* 第 1 步：fork 造一个进程出来。
 * 用法：p1 two        一次调用两次返回，父子各拿到什么
 *      p1 fd         打开的文件与它的偏移在父子之间是共享还是各一份
 *      p1 cow <MiB> [nohuge]
 *                    在一个已占用这么多内存的进程里 fork，量耗时、常驻内存与缺页次数；
 *                    加 nohuge 就禁掉透明大页，页表项的个数因此涨到 512 倍 */
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <fcntl.h>
#include <time.h>
#include <sys/wait.h>
#include <sys/resource.h>
#include <sys/mman.h>

static int global = 1;                               /* 父子各一份的全局变量 */

static double now(void) {
  struct timespec t;
  clock_gettime(CLOCK_MONOTONIC, &t);
  return t.tv_sec + t.tv_nsec * 1e-9;
}

/* 从 /proc/self/status 或 /proc/self/smaps_rollup 里取一项，单位是 KiB */
static long kib(const char *file, const char *key) {
  char path[64], line[256];
  snprintf(path, sizeof path, "/proc/self/%s", file);
  FILE *f = fopen(path, "r");
  size_t n = strlen(key);
  long v = -1;
  while (f && fgets(line, sizeof line, f))
    if (strncmp(line, key, n) == 0) { v = strtol(line + n, NULL, 10); break; }
  if (f) fclose(f);
  return v;
}

static int two(void) {
  pid_t r = fork();                                  /* 同一条调用，父子各返回一次 */
  if (r < 0) return 1;
  global++;
  if (r == 0) {
    printf("子进程 fork 返回 %d，自己的进程号 %d，父进程号 %d，global=%d 在 %p\n",
           (int)r, (int)getpid(), (int)getppid(), global, (void *)&global);
    fflush(stdout);
    _exit(0);
  }
  int st;
  waitpid(r, &st, 0);
  printf("父进程 fork 返回 %d，自己的进程号 %d，global=%d 在 %p\n",
         (int)r, (int)getpid(), global, (void *)&global);
  return 0;
}

static int fdtest(const char *shared_path, const char *own_path) {
  /* 先在 fork 之前打开：父子的描述符指向同一个打开文件描述，偏移因此是同一个 */
  int fd = open(shared_path, O_WRONLY | O_CREAT | O_TRUNC, 0644);
  if (fd < 0) return 1;
  pid_t kid = fork();
  if (kid == 0) {
    if (write(fd, "Hello", 5) != 5) _exit(1);
    int own = open(own_path, O_WRONLY | O_CREAT | O_TRUNC, 0644);
    if (own < 0 || write(own, "Hello", 5) != 5) _exit(1);
    _exit(0);
  }
  int st;
  waitpid(kid, &st, 0);                               /* 等子进程写完再写，顺序才确定 */
  if (write(fd, "World", 5) != 5) return 1;
  close(fd);
  /* 再在 fork 之后各自 open：两个打开文件描述互不相干，偏移各从 0 开始 */
  int own = open(own_path, O_WRONLY);
  if (own < 0 || write(own, "World", 5) != 5) return 1;
  close(own);
  return 0;
}

static int cow(long mib, int nohuge) {
  long n = mib * 1024 * 1024;
  char *buf = mmap(NULL, n, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
  if (buf == MAP_FAILED) return 1;
  if (nohuge) madvise(buf, n, MADV_NOHUGEPAGE);       /* 禁掉透明大页，逼内核按 4 KiB 建页表 */
  for (long i = 0; i < n; i += 4096) buf[i] = 1;      /* 逐页写一遍，全部变成常驻 */
  long before = kib("status", "VmRSS:");
  long huge = kib("smaps_rollup", "AnonHugePages:");
  double t0 = now();
  pid_t kid = fork();
  if (kid == 0) {
    struct rusage ru0, ru1;
    long rss = kib("status", "VmRSS:");
    long shared = kib("smaps_rollup", "Shared_Dirty:");
    long priv = kib("smaps_rollup", "Private_Dirty:");
    getrusage(RUSAGE_SELF, &ru0);
    for (long i = 0; i < n; i += 4096) buf[i] = 2;    /* 每页写一个字节，各触发一次写时复制 */
    getrusage(RUSAGE_SELF, &ru1);
    printf("子进程 刚 fork 完常驻 %ld KiB，与父进程共享的脏页 %ld KiB，自己的脏页 %ld KiB\n",
           rss, shared, priv);
    printf("子进程 写过 %ld 页之后共享的脏页 %ld KiB，自己的脏页 %ld KiB，次缺页 %ld 次\n",
           n / 4096, kib("smaps_rollup", "Shared_Dirty:"),
           kib("smaps_rollup", "Private_Dirty:"), ru1.ru_minflt - ru0.ru_minflt);
    fflush(stdout);
    _exit(0);
  }
  double t1 = now();
  int st;
  waitpid(kid, &st, 0);
  printf("占用 %ld MiB（常驻 %ld KiB，其中大页 %ld KiB，页表项约 %ld 个）"
         "的进程 fork 一次用了 %.3f 毫秒\n",
         mib, before, huge, (n - huge * 1024) / 4096 + huge / 2048, (t1 - t0) * 1e3);
  munmap(buf, n);
  return 0;
}

int main(int argc, char **argv) {
  if (argc > 1 && strcmp(argv[1], "two") == 0) return two();
  if (argc > 3 && strcmp(argv[1], "fd") == 0) return fdtest(argv[2], argv[3]);
  if (argc > 2 && strcmp(argv[1], "cow") == 0)
    return cow(atol(argv[2]), argc > 3 && strcmp(argv[3], "nohuge") == 0);
  fputs("用法：p1 two | p1 fd <共享路径> <各自路径> | p1 cow <MiB> [nohuge]\n", stderr);
  return 2;
}
