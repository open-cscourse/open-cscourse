// 第 1 步：写时复制与惰性分配的机制一侧。fork 之后页表项被标成只读，读不缺页而写缺页；
// 一次写只分裂一个页。另一头量出“答应”几乎免费而“兑现”按页收费。
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/resource.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

static long PG;
static volatile int sink;

static double now(void) {
  struct timespec t;
  clock_gettime(CLOCK_MONOTONIC, &t);
  return t.tv_sec * 1e6 + t.tv_nsec / 1e3;          // 微秒
}

static void faults(long *mi, long *ma) {
  struct rusage u;
  getrusage(RUSAGE_SELF, &u);
  *mi = u.ru_minflt;
  *ma = u.ru_majflt;
}

// 从 /proc/self/smaps_rollup 里取一个字段，单位 KiB
static long rollup(const char *key) {
  FILE *f = fopen("/proc/self/smaps_rollup", "r");
  char line[256];
  long v = -1;
  size_t k = strlen(key);
  while (f && fgets(line, sizeof line, f))
    if (strncmp(line, key, k) == 0 && line[k] == ':') { v = atol(line + k + 1); break; }
  if (f) fclose(f);
  return v;
}

int main(void) {
  PG = sysconf(_SC_PAGESIZE);
  size_t n = 4096;                                  // 16 MiB，分成 4096 个普通页
  char *a = mmap(NULL, (size_t)PG * n, PROT_READ | PROT_WRITE,
                 MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
  if (a == MAP_FAILED) return 1;
  madvise(a, (size_t)PG * n, MADV_NOHUGEPAGE);
  for (size_t i = 0; i < n; i++) a[PG * i] = (char)i; // 全部写一遍，变成私有的脏页
  printf("before_fork private_dirty_kb=%ld shared_dirty_kb=%ld\n",
         rollup("Private_Dirty"), rollup("Shared_Dirty"));

  fflush(stdout);                                   // 别让缓冲区里的字节被 fork 复制一份
  pid_t kid = fork();
  if (kid == 0) {
    long mi0, ma0, mi1, ma1;
    (void)now();                                    // 先调一次，别让它自己的缺页混进计数
    faults(&mi0, &ma0);
    for (size_t i = 0; i < 64; i++) sink = a[PG * i];  // 读 64 个页：表项有效，一次也不缺页
    faults(&mi1, &ma1);
    printf("child_after_fork private_dirty_kb=%ld shared_dirty_kb=%ld\n",
           rollup("Private_Dirty"), rollup("Shared_Dirty"));
    printf("child_read pages=64 minor=%ld major=%ld\n", mi1 - mi0, ma1 - ma0);

    faults(&mi0, &ma0);
    double t0 = now();
    a[PG * 10] = 99;                                // 写一个页：写保护异常，复制这一个页
    double t1 = now();
    faults(&mi1, &ma1);
    printf("child_write_one minor=%ld major=%ld us=%.2f private_dirty_kb=%ld\n",
           mi1 - mi0, ma1 - ma0, t1 - t0, rollup("Private_Dirty"));

    faults(&mi0, &ma0);
    a[PG * 10] = 98;                                // 同一个页再写：已经是自己的，不再缺页
    faults(&mi1, &ma1);
    printf("child_write_again minor=%ld\n", mi1 - mi0);

    faults(&mi0, &ma0);
    for (size_t i = 0; i < n; i++) a[PG * i] = 1;   // 整块写一遍，逐页分裂
    faults(&mi1, &ma1);
    printf("child_write_all pages=%zu minor=%ld private_dirty_kb=%ld shared_dirty_kb=%ld\n",
           n, mi1 - mi0, rollup("Private_Dirty"), rollup("Shared_Dirty"));
    fflush(stdout);
    _exit(0);
  }
  int st;
  waitpid(kid, &st, 0);
  printf("parent_after_child a10=%d private_dirty_kb=%ld\n",
         a[PG * 10], rollup("Private_Dirty"));
  munmap(a, (size_t)PG * n);

  // 惰性分配：答应一片地址空间几乎不花时间，而且与大小无关
  printf("lazy");
  for (int sh = 20; sh <= 34; sh += 2) {
    size_t len = (size_t)1 << sh;
    double t0 = now();
    char *p = mmap(NULL, len, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    double t1 = now();
    if (p == MAP_FAILED) { printf(" %zuMiB=failed", len >> 20); continue; }
    printf(" %zuMiB=%.1fus", len >> 20, t1 - t0);
    munmap(p, len);
  }
  printf("\n");

  // 兑现则按页收费。同一片 128 MiB 先只答应、再逐页兑现，两头的时间差了五个数量级。
  size_t len = (size_t)128 << 20;
  double t0 = now();
  char *p = mmap(NULL, len, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
  double t1 = now();
  if (p == MAP_FAILED) return 1;
  madvise(p, len, MADV_NOHUGEPAGE);
  double promise = t1 - t0;
  t0 = now();
  for (size_t off = 0; off < len; off += PG) p[off] = 1;
  t1 = now();
  printf("promise_us=%.1f redeem_ms=%.1f us_per_page=%.2f ratio=%.0f\n",
         promise, (t1 - t0) / 1000, (t1 - t0) / (double)(len / PG), (t1 - t0) / promise);
  munmap(p, len);
  return 0;
}
