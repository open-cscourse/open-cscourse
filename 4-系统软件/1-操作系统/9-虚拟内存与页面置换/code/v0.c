// 第 0 步：一次缺页走了哪条路。分别制造匿名页的首次访问、文件页的首次访问和真正的
// 非法访问，用次缺页与主缺页的计数、信号编号与 si_code 把它们分开。
#include <fcntl.h>
#include <setjmp.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/resource.h>
#include <time.h>
#include <unistd.h>

static long PG;
static volatile int sink;

static void faults(long *mi, long *ma) {            // 本进程至今的次缺页与主缺页次数
  struct rusage u;
  getrusage(RUSAGE_SELF, &u);
  *mi = u.ru_minflt;
  *ma = u.ru_majflt;
}

static double now(void) {
  struct timespec t;
  clock_gettime(CLOCK_MONOTONIC, &t);
  return t.tv_sec * 1e6 + t.tv_nsec / 1e3;          // 微秒
}

static long rss_kb(void) {                          // /proc/self/statm 的第二项是常驻页数
  FILE *f = fopen("/proc/self/statm", "r");
  long total, res = 0;
  if (f && fscanf(f, "%ld %ld", &total, &res) != 2) res = 0;
  if (f) fclose(f);
  return res * PG / 1024;
}

static sigjmp_buf jb;
static int got_sig, got_code;
static void *got_addr;

static void handler(int s, siginfo_t *si, void *ctx) {
  (void)ctx;
  got_sig = s;
  got_code = si->si_code;
  got_addr = si->si_addr;
  siglongjmp(jb, 1);                                // 跳回去，一次非法访问不终止进程
}

static int probe(volatile char *p, int write) {
  struct sigaction sa, old_segv, old_bus;
  memset(&sa, 0, sizeof sa);
  sa.sa_sigaction = handler;
  sa.sa_flags = SA_SIGINFO;
  sigaction(SIGSEGV, &sa, &old_segv);
  sigaction(SIGBUS, &sa, &old_bus);
  got_sig = 0;
  int hit = 0;
  if (sigsetjmp(jb, 1) == 0) {
    if (write) *p = 1; else sink = *p;
  } else {
    hit = 1;
  }
  sigaction(SIGSEGV, &old_segv, NULL);
  sigaction(SIGBUS, &old_bus, NULL);
  return hit;
}

int main(void) {
  PG = sysconf(_SC_PAGESIZE);
  long mi0, ma0, mi1, ma1;
  double t0 = now(), t1 = now();                    // 先调一次，别让第一次调用的开销混进来
  (void)t0; (void)t1;
  printf("page=%ld\n", PG);

  // 一、匿名页。映射完一个物理页也没有，首次访问才由缺页带进来，内容是零。
  size_t n = 1024;
  char *a = mmap(NULL, (size_t)PG * n, PROT_READ | PROT_WRITE,
                 MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
  if (a == MAP_FAILED) return 1;
  madvise(a, (size_t)PG * n, MADV_NOHUGEPAGE);      // 排除大页，一次缺页只带进一个页
  faults(&mi0, &ma0);
  t0 = now();
  sink = a[0];                                      // 读一个从来没碰过的匿名页
  t1 = now();
  faults(&mi1, &ma1);
  printf("anon_read minor=%ld major=%ld zero=%d us=%.2f\n",
         mi1 - mi0, ma1 - ma0, a[0] == 0, t1 - t0);

  faults(&mi0, &ma0);
  sink = a[0];                                      // 同一个页再访问：表项已经有效，不再缺页
  sink = a[1];
  faults(&mi1, &ma1);
  printf("anon_again minor=%ld major=%ld\n", mi1 - mi0, ma1 - ma0);

  faults(&mi0, &ma0);
  t0 = now();
  a[PG * 2] = 1;                                    // 写一个从来没碰过的匿名页
  t1 = now();
  faults(&mi1, &ma1);
  printf("anon_write minor=%ld major=%ld us=%.2f\n", mi1 - mi0, ma1 - ma0, t1 - t0);

  faults(&mi0, &ma0);
  sink = a[PG * 3];                                 // 先读后写同一个页：两次缺页
  a[PG * 3] = 1;
  faults(&mi1, &ma1);
  printf("anon_read_then_write minor=%ld major=%ld\n", mi1 - mi0, ma1 - ma0);

  // 只读地碰过 n 个匿名页之后常驻内存不涨，说明它们全都指着同一个共享零页
  long r0 = rss_kb();
  faults(&mi0, &ma0);
  for (size_t i = 8; i < n; i++) sink = a[PG * i];
  long r1 = rss_kb();
  faults(&mi1, &ma1);
  printf("zero_page pages=%zu minor=%ld rss_delta_kb=%ld\n", n - 8, mi1 - mi0, r1 - r0);
  for (size_t i = 8; i < n; i++) a[PG * i] = 1;     // 写一遍，这才真的要物理页
  printf("after_write rss_delta_kb=%ld\n", rss_kb() - r0);
  munmap(a, (size_t)PG * n);

  // 二、文件页。先把文件写好、让它离开页缓存，再映射进来访问。
  char path[] = "/var/tmp/oc419-v0.XXXXXX";
  int fd = mkstemp(path);
  if (fd < 0) return 1;
  size_t flen = (size_t)PG * 1024;                  // 4 MiB
  char *buf = malloc(flen);
  memset(buf, 'x', flen);
  if (write(fd, buf, flen) != (ssize_t)flen) return 1;
  free(buf);
  fsync(fd);
  posix_fadvise(fd, 0, 0, POSIX_FADV_DONTNEED);     // 请内核丢掉这个文件的页缓存
  char *f = mmap(NULL, flen, PROT_READ, MAP_PRIVATE, fd, 0);
  if (f == MAP_FAILED) return 1;
  unsigned char *vec = malloc(flen / PG);
  mincore(f, flen, vec);
  int res = 0;
  for (size_t i = 0; i < flen / PG; i++) res += vec[i] & 1;
  printf("file_resident_before=%d/%zu\n", res, flen / PG);

  faults(&mi0, &ma0);
  t0 = now();
  sink = f[0];                                      // 页缓存里没有，必须等磁盘
  t1 = now();
  faults(&mi1, &ma1);
  mincore(f, flen, vec);
  res = 0;
  for (size_t i = 0; i < flen / PG; i++) res += vec[i] & 1;
  printf("file_cold minor=%ld major=%ld us=%.2f readahead=%d\n",
         mi1 - mi0, ma1 - ma0, t1 - t0, res);

  // 连着取 63 个相隔 64 KiB 的冷页，量一次主缺页的平均代价
  faults(&mi0, &ma0);
  t0 = now();
  for (int i = 1; i < 64; i++) sink = f[(size_t)PG * 16 * i];
  t1 = now();
  faults(&mi1, &ma1);
  printf("file_major n=%ld us_each=%.0f\n", ma1 - ma0, (t1 - t0) / (ma1 - ma0));

  // 整个文件都在页缓存里之后重新映射一次：页表项仍要重建，但不必碰磁盘
  munmap(f, flen);
  posix_fadvise(fd, 0, 0, POSIX_FADV_WILLNEED);
  f = mmap(NULL, flen, PROT_READ, MAP_PRIVATE, fd, 0);
  mincore(f, flen, vec);
  res = 0;
  for (size_t i = 0; i < flen / PG; i++) res += vec[i] & 1;
  printf("file_resident_after=%d/%zu\n", res, flen / PG);
  faults(&mi0, &ma0);
  t0 = now();
  for (size_t i = 0; i < 256; i++) sink = f[PG * i];  // 连着碰 256 个相邻的热页
  t1 = now();
  faults(&mi1, &ma1);
  printf("file_warm pages=256 minor=%ld major=%ld us=%.2f\n",
         mi1 - mi0, ma1 - ma0, t1 - t0);
  munmap(f, flen);
  free(vec);

  // 三、非法访问。地址根本没有映射，地址合法但权限不够，以及越过文件末尾。
  faults(&mi0, &ma0);
  char *gap = mmap(NULL, (size_t)PG, PROT_NONE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
  munmap(gap, (size_t)PG);                          // 还回去，这个地址此后没有任何映射
  int hit = probe(gap, 0);
  printf("unmapped hit=%d signal=%d code=%d addr_ok=%d\n",
         hit, got_sig, got_code, got_addr == gap);

  char *ro = mmap(NULL, (size_t)PG, PROT_READ, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
  sink = ro[0];                                     // 读是允许的
  hit = probe(ro, 1);                               // 写一个只读页
  printf("readonly hit=%d signal=%d code=%d addr_ok=%d\n",
         hit, got_sig, got_code, got_addr == ro);
  munmap(ro, (size_t)PG);

  int fd2 = open(path, O_RDWR);
  if (ftruncate(fd2, PG)) return 1;                 // 文件只剩一个页长
  char *shortf = mmap(NULL, (size_t)PG * 2, PROT_READ, MAP_SHARED, fd2, 0);
  sink = shortf[0];
  hit = probe(shortf + PG, 0);                      // 第二个页落在文件末尾之后
  printf("past_eof hit=%d signal=%d code=%d\n", hit, got_sig, got_code);
  faults(&mi1, &ma1);
  printf("illegal_total minor=%ld major=%ld\n", mi1 - mi0, ma1 - ma0);

  munmap(shortf, (size_t)PG * 2);
  close(fd2);
  close(fd);
  unlink(path);
  return 0;
}
