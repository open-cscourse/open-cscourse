// 第 3 步：向内核要内存的两条路，brk 与 mmap。
// 用法：./m3 brk 看堆的边界怎么动；./m3 thr 找出 glibc 换路的那个请求大小；
//       ./m3 file 比较匿名映射与文件映射；./m3 touch [MiB] 量“要到的”与“用上的”差多少。
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <fcntl.h>
#include <malloc.h>
#include <sys/mman.h>
#include <sys/resource.h>
#include <sys/wait.h>

static long status_kb(const char *key) {           // 从 /proc/self/status 取一项，单位 KiB
  FILE *f = fopen("/proc/self/status", "r");
  char line[256];
  long v = -1;
  while (fgets(line, sizeof line, f))
    if (strncmp(line, key, strlen(key)) == 0) { sscanf(line + strlen(key), " %ld", &v); break; }
  fclose(f);
  return v;
}

// 在 /proc/self/maps 里找出包含某个地址的那一段，返回它的起止与名字。
static int find_map(unsigned long a, unsigned long *lo, unsigned long *hi, char *name, size_t n) {
  FILE *f = fopen("/proc/self/maps", "r");
  char line[512];
  int found = 0;
  while (fgets(line, sizeof line, f)) {
    unsigned long l, h;
    char perm[8], path[256] = "";
    if (sscanf(line, "%lx-%lx %7s %*x %*s %*u %255[^\n]", &l, &h, perm, path) < 3) continue;
    if (a >= l && a < h) {
      *lo = l, *hi = h, found = 1;
      char *p = path;
      while (*p == ' ') p++;
      snprintf(name, n, "%s", *p ? p : "匿名");
      break;
    }
  }
  fclose(f);
  return found;
}

static int cmd_brk(void) {
  void *b0 = sbrk(0);
  printf("起始的 brk = %p，[heap] ", b0);
  unsigned long lo, hi;
  char name[256];
  if (find_map((unsigned long)b0 - 1, &lo, &hi, name, sizeof name))
    printf("= %#lx..%#lx 共 %ldK（%s）\n", lo, hi, (long)(hi - lo) / 1024, name);
  else
    printf("还不存在\n");

  // 每次要 100 个字节，看 brk 什么时候动一次、一次动多少。
  long prev = (long)(intptr_t)sbrk(0), steps = 0, first_step = 0;
  for (int i = 0; i < 4000; i++) {
    void *p = malloc(100);
    if (!p) return 1;
    long now = (long)(intptr_t)sbrk(0);
    if (now != prev) {
      steps++;
      if (steps == 1) first_step = now - prev;
      printf("  第 %4d 次 malloc(100) 之后 brk 从 %#lx 推到 %#lx，涨了 %ldK\n", i + 1,
             (unsigned long)prev, (unsigned long)now, (now - prev) / 1024);
      prev = now;
    }
  }
  // 直接用 brk 自己要一段，再退回去，/proc 里看得见它的两端。
  void *base = sbrk(0);
  void *got = sbrk(256 * 1024);
  long after = (long)(intptr_t)sbrk(0);
  unsigned long l2, h2;
  find_map((unsigned long)base, &l2, &h2, name, sizeof name);
  printf("sbrk(256K) 返回 %p，brk 现在 %#lx，[heap] 长到 %ldK\n", got, (unsigned long)after,
         (long)(h2 - l2) / 1024);
  brk(base);
  find_map((unsigned long)base - 1, &l2, &h2, name, sizeof name);
  printf("brk 退回去之后 [heap] 剩 %ldK\n", (long)(h2 - l2) / 1024);
  printf("brk_steps=%ld first_step=%ldK\n", steps, first_step / 1024);
  return 0;
}

// glibc 的 malloc 对小请求从堆上切，对大请求直接 mmap 一段独立映射。
// 判断办法是看返回的地址落在 [heap] 里还是落在一段单独的匿名映射里。
static int from_mmap(void *p, long *vma_kb) {
  unsigned long lo, hi;
  char name[256];
  if (!find_map((unsigned long)p, &lo, &hi, name, sizeof name)) return -1;
  *vma_kb = (long)(hi - lo) / 1024;
  return strcmp(name, "[heap]") != 0;
}

// 每个请求都放在一个刚启动的子进程里单独试，否则前面的 malloc 已经把堆撑大，
// 后来的请求直接从堆顶切走就看不出换路的那一刻了。
static int probe_child(long size) {
  int fd[2];
  if (pipe(fd)) return -1;
  pid_t pid = fork();
  if (pid == 0) {
    close(fd[0]);
    void *p = malloc((size_t)size);
    long kb = 0;
    int mm = p ? from_mmap(p, &kb) : -1;
    char buf[64];
    int k = snprintf(buf, sizeof buf, "%d %ld\n", mm, kb);
    if (write(fd[1], buf, (size_t)k) != k) _exit(1);
    _exit(0);
  }
  close(fd[1]);
  char buf[64] = "";
  if (read(fd[0], buf, sizeof buf - 1) <= 0) { close(fd[0]); return -1; }
  close(fd[0]);
  int st, mm = -1;
  long kb = 0;
  waitpid(pid, &st, 0);
  sscanf(buf, "%d %ld", &mm, &kb);
  return mm;
}

// glibc 的 mmap 阈值会自己往上长：一个用 mmap 要来的块被释放之后，阈值升到这个块的大小，
// 同样大的下一个请求于是改从堆上切，再大一倍才又走 mmap。这一段也放在干净的子进程里跑。
static int dyn_test(long n) {
  fflush(stdout);
  pid_t pid = fork();
  if (pid != 0) {
    int st = 0;
    waitpid(pid, &st, 0);
    return WIFEXITED(st) ? WEXITSTATUS(st) : 1;
  }
  void *warm = malloc(1024);
  long kb = 0;
  void *a = malloc((size_t)n);
  int m1 = from_mmap(a, &kb);
  free(a);
  void *b = malloc((size_t)n);
  int m2 = from_mmap(b, &kb);
  free(b);
  void *c = malloc((size_t)n * 2);
  int m3 = from_mmap(c, &kb);
  printf("dyn first=%s second=%s double=%s\n", m1 ? "mmap" : "heap", m2 ? "mmap" : "heap",
         m3 ? "mmap" : "heap");
  free(c), free(warm);
  fflush(stdout);
  _exit(0);
}

static int cmd_threshold(void) {
  static const long size[] = { 1024, 64 * 1024, 120 * 1024, 131056, 131057, 1024 * 1024 };
  for (size_t i = 0; i < sizeof size / sizeof size[0]; i++)
    printf("  malloc(%7ld) -> %s\n", size[i],
           probe_child(size[i]) ? "单独的匿名映射" : "[heap] 之内");
  long lo = 1024, hi = 1024 * 1024;              // 二分出换路的那个请求大小
  while (hi - lo > 1) {
    long mid = (lo + hi) / 2;
    if (probe_child(mid)) hi = mid; else lo = mid;
  }
  printf("threshold=%ld default=%ld\n", hi, (long)128 * 1024);
  return dyn_test(1024 * 1024);
}

static int cmd_file(void) {
  const char *path = "/tmp/m3-map.bin";
  long n = 1 << 20;
  int fd = open(path, O_RDWR | O_CREAT | O_TRUNC, 0600);
  if (fd < 0) return 1;
  if (ftruncate(fd, n)) return 1;
  if (pwrite(fd, "A", 1, 0) != 1) return 1;

  char *priv = mmap(NULL, (size_t)n, PROT_READ | PROT_WRITE, MAP_PRIVATE, fd, 0);
  char *shar = mmap(NULL, (size_t)n, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
  char *anon = mmap(NULL, (size_t)n, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
  if (priv == MAP_FAILED || shar == MAP_FAILED || anon == MAP_FAILED) return 1;
  printf("文件的第一个字节经私有映射读出来是 %c，经共享映射读出来是 %c\n", priv[0], shar[0]);
  for (int i = 0; i < 4; i++) priv[i * 4096] = 'P';      // 私有映射上写四页，第一页写在偏移 0
  for (int i = 0; i < 8; i++) shar[i * 4096 + 1] = 'S';  // 共享映射上写八页，第一页写在偏移 1
  for (int i = 0; i < 16; i++) anon[i * 4096] = 'N';     // 匿名映射上写十六页
  if (msync(shar, (size_t)n, MS_SYNC)) return 1;
  char buf[4] = { 0 };
  if (pread(fd, buf, 2, 0) != 2) return 1;
  printf("改过之后文件头两个字节是 %c%c：私有映射的改动没有落到文件上，共享映射的落上了\n",
         buf[0], buf[1]);

  // smaps 里的 Anonymous 一项把两类页分开：文件映射的页有后备文件，匿名映射的页没有。
  FILE *f = fopen("/proc/self/smaps", "r");
  char line[512];
  unsigned long cur = 0;
  long a_file = -1, a_anon = -1, a_shar = -1, r_file = -1, r_anon = -1, r_shar = -1;
  while (fgets(line, sizeof line, f)) {
    unsigned long lo, hi;
    if (sscanf(line, "%lx-%lx ", &lo, &hi) == 2) cur = lo;
    long v;
    if (sscanf(line, "Anonymous: %ld", &v) == 1) {
      if (cur == (unsigned long)priv) a_file = v;
      if (cur == (unsigned long)anon) a_anon = v;
      if (cur == (unsigned long)shar) a_shar = v;
    }
    if (sscanf(line, "Rss: %ld", &v) == 1) {
      if (cur == (unsigned long)priv) r_file = v;
      if (cur == (unsigned long)anon) r_anon = v;
      if (cur == (unsigned long)shar) r_shar = v;
    }
  }
  fclose(f);
  printf("私有文件映射 Rss=%ldK 其中匿名 %ldK；共享文件映射 Rss=%ldK 其中匿名 %ldK；"
         "匿名映射 Rss=%ldK 其中匿名 %ldK\n", r_file, a_file, r_shar, a_shar, r_anon, a_anon);
  printf("file_anon=%ldK shared_anon=%ldK anon_anon=%ldK private_write_visible=%s\n", a_file,
         a_shar, a_anon, buf[0] == 'A' ? "no" : "yes");
  munmap(priv, (size_t)n), munmap(shar, (size_t)n), munmap(anon, (size_t)n);
  close(fd);
  unlink(path);
  return 0;
}

// 映射一大片而不去碰它，常驻内存几乎不涨；碰过的页才真的有物理内存。
// 透明大页开着的时候，碰一个字节会把整个 2 MiB 都带进来，所以两种情形分开量。
static int cmd_touch(long mib, int huge) {
  long n = mib << 20, page = sysconf(_SC_PAGESIZE);
  long vm0 = status_kb("VmSize:"), rss0 = status_kb("VmRSS:");
  char *p = mmap(NULL, (size_t)n, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
  if (p == MAP_FAILED) return 1;
  if (madvise(p, (size_t)n, huge ? MADV_HUGEPAGE : MADV_NOHUGEPAGE)) return 1;
  long vm1 = status_kb("VmSize:"), rss1 = status_kb("VmRSS:");

  struct rusage r0, r1, r2;
  getrusage(RUSAGE_SELF, &r0);
  for (long i = 0; i < n; i += 2 << 20) p[i] = 1;   // 每 2 MiB 碰一个字节
  long rss2 = status_kb("VmRSS:");
  getrusage(RUSAGE_SELF, &r1);
  for (long i = 0; i < n; i += page) p[i] = 1;      // 每一页都碰一个字节
  long rss3 = status_kb("VmRSS:");
  getrusage(RUSAGE_SELF, &r2);
  printf("huge=%s reserve=%ldMiB vsize=%ld->%ldK rss=%ld->%ldK\n", huge ? "yes" : "no", mib, vm0,
         vm1, rss0, rss1);
  printf("  每 2 MiB 碰一下之后 rss=%ldK，缺页 %ld 次；每页都碰之后 rss=%ldK，再缺页 %ld 次\n",
         rss2, r1.ru_minflt - r0.ru_minflt, rss3, r2.ru_minflt - r1.ru_minflt);
  printf("vgrow=%ldK rss_reserve=%ldK rss_sparse=%ldK rss_full=%ldK faults=%ld\n", vm1 - vm0,
         rss1 - rss0, rss2 - rss1, rss3 - rss1, r2.ru_minflt - r0.ru_minflt);
  munmap(p, (size_t)n);
  return 0;
}

int main(int argc, char **argv) {
  const char *cmd = argc > 1 ? argv[1] : "brk";
  if (strcmp(cmd, "brk") == 0) return cmd_brk();
  if (strcmp(cmd, "thr") == 0) return cmd_threshold();
  if (strcmp(cmd, "file") == 0) return cmd_file();
  if (strcmp(cmd, "touch") == 0)
    return cmd_touch(argc > 2 ? atol(argv[2]) : 256, argc > 3 && argv[3][0] == 'h');
  return 1;
}
