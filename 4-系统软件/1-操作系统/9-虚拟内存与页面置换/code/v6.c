// 第 6 步：大页减少的是什么，以及交换与压缩在本机上怎么观察。
// 同一片 512 MiB 分别用普通页和透明大页支撑，比较页表占用与随机访问的速度。
// 用法：v6 pte | v6 swap
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <time.h>
#include <unistd.h>

static long PG;
static volatile long sink;

static double now(void) {
  struct timespec t;
  clock_gettime(CLOCK_MONOTONIC, &t);
  return t.tv_sec + t.tv_nsec / 1e9;
}

static long status(const char *key) {               // /proc/self/status 里的一项，单位 KiB
  FILE *f = fopen("/proc/self/status", "r");
  char line[256];
  long v = -1;
  size_t k = strlen(key);
  while (f && fgets(line, sizeof line, f))
    if (strncmp(line, key, k) == 0 && line[k] == ':') { v = atol(line + k + 1); break; }
  if (f) fclose(f);
  return v;
}

static long rollup(const char *key) {               // /proc/self/smaps_rollup 里的一项
  FILE *f = fopen("/proc/self/smaps_rollup", "r");
  char line[256];
  long v = -1;
  size_t k = strlen(key);
  while (f && fgets(line, sizeof line, f))
    if (strncmp(line, key, k) == 0 && line[k] == ':') { v = atol(line + k + 1); break; }
  if (f) fclose(f);
  return v;
}

static long sysfile(const char *path) {
  FILE *f = fopen(path, "r");
  long v = -1;
  if (f && fscanf(f, "%ld", &v) != 1) v = -1;
  if (f) fclose(f);
  return v;
}

static long meminfo(const char *key) {
  FILE *f = fopen("/proc/meminfo", "r");
  char line[256];
  long v = -1;
  size_t k = strlen(key);
  while (f && fgets(line, sizeof line, f))
    if (strncmp(line, key, k) == 0 && line[k] == ':') { v = atol(line + k + 1); break; }
  if (f) fclose(f);
  return v;
}

static long vmstat(const char *key) {
  FILE *f = fopen("/proc/vmstat", "r");
  char line[256];
  long v = -1;
  size_t k = strlen(key);
  while (f && fgets(line, sizeof line, f))
    if (strncmp(line, key, k) == 0 && line[k] == ' ') { v = atol(line + k + 1); break; }
  if (f) fclose(f);
  return v;
}

int main(int argc, char **argv) {
  PG = sysconf(_SC_PAGESIZE);
  const char *mode = argc > 1 ? argv[1] : "pte";
  if (strcmp(mode, "swap") == 0) {
    printf("swaptotal_kb=%ld pswpin=%ld pswpout=%ld swapcached_kb=%ld\n",
           meminfo("SwapTotal"), vmstat("pswpin"), vmstat("pswpout"),
           meminfo("SwapCached"));
    printf("ksm_run=%ld ksm_pages_shared=%ld hugetlb_2mib_total=%ld anonhuge_kb=%ld\n",
           sysfile("/sys/kernel/mm/ksm/run"), sysfile("/sys/kernel/mm/ksm/pages_shared"),
           sysfile("/sys/kernel/mm/hugepages/hugepages-2048kB/nr_hugepages"),
           meminfo("AnonHugePages"));
    printf("hpage_pmd_size=%ld hugepagesize_kb=%ld\n",
           sysfile("/sys/kernel/mm/transparent_hugepage/hpage_pmd_size"),
           meminfo("Hugepagesize"));
    return 0;
  }

  size_t len = (size_t)512 << 20;
  long npage = (long)(len / PG);
  for (int huge = 0; huge < 2; huge++) {
    long pte0 = status("VmPTE");
    char *p = mmap(NULL, len, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    if (p == MAP_FAILED) return 1;
    madvise(p, len, huge ? MADV_HUGEPAGE : MADV_NOHUGEPAGE);
    for (size_t off = 0; off < len; off += PG) p[off] = 1;
    long pte1 = status("VmPTE");
    long anonhuge = rollup("AnonHugePages");
    // 随机访问：每次落在一个不同的页上，地址翻译缓存几乎必然失效
    unsigned long r = 99991;
    double t0 = now();
    long n = 2000000;
    for (long i = 0; i < n; i++) {
      r ^= r << 13; r ^= r >> 7; r ^= r << 17;
      sink = p[(size_t)(r % (unsigned long)npage) * PG];
    }
    double t1 = now();
    printf("%s vmpte_kb=%ld pte_per_page=%.1f anonhuge_kb=%ld ns_per_access=%.1f\n",
           huge ? "thp " : "base", pte1 - pte0, (pte1 - pte0) * 1024.0 / npage, anonhuge,
           (t1 - t0) * 1e9 / (double)n);
    munmap(p, len);
  }
  printf("pages=%ld pte_bytes_if_4k=%ld\n", npage, npage * 8);
  return 0;
}
