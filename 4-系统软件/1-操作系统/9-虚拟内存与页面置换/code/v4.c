// 第 4 步：真实系统怎么用一位访问位近似。读出 /proc/meminfo 里的活跃与不活跃两条链，
// 给页缓存加压看它们怎么动；再读 /proc/vmstat 里后台回收与直接回收的扫描和回收计数。
// 用法：v4 lists <MiB> | v4 stat
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <signal.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

static double now(void) {
  struct timespec t;
  clock_gettime(CLOCK_MONOTONIC, &t);
  return t.tv_sec * 1e6 + t.tv_nsec / 1e3;
}

static long field(const char *path, const char *key) {   // 取 "键: 值" 或 "键 值" 里的值
  FILE *f = fopen(path, "r");
  char line[256];
  long v = -1;
  size_t k = strlen(key);
  while (f && fgets(line, sizeof line, f))
    if (strncmp(line, key, k) == 0 && (line[k] == ':' || line[k] == ' ')) {
      v = atol(line + k + 1);
      break;
    }
  if (f) fclose(f);
  return v;
}

static long only(const char *path) {                // 整个文件就是一个数
  FILE *f = fopen(path, "r");
  long v = -1;
  if (f && fscanf(f, "%ld", &v) != 1) v = -1;
  if (f) fclose(f);
  return v;
}

static char lru_saved[32];                          // 多代 LRU 原来的设置，退出时要还回去
static void lru_restore(void) {
  if (!lru_saved[0]) return;
  FILE *f = fopen("/sys/kernel/mm/lru_gen/enabled", "w");
  if (f) { fputs(lru_saved, f); fclose(f); }
  lru_saved[0] = 0;
}
static void on_signal(int s) { (void)s; lru_restore(); _exit(1); }

static void lists(long *af, long *inf, long *aa, long *ia) {
  *af = field("/proc/meminfo", "Active(file)");
  *inf = field("/proc/meminfo", "Inactive(file)");
  *aa = field("/proc/meminfo", "Active(anon)");
  *ia = field("/proc/meminfo", "Inactive(anon)");
}

static long sweep(int fd, size_t len, char *buf, size_t bufsz) {   // 顺序读一遍，返回字节数
  lseek(fd, 0, SEEK_SET);
  long got = 0;
  while ((size_t)got < len) {
    ssize_t k = read(fd, buf, bufsz);
    if (k <= 0) break;
    got += k;
  }
  return got;
}

int main(int argc, char **argv) {
  const char *mode = argc > 1 ? argv[1] : "stat";
  if (strcmp(mode, "stat") == 0) {
    printf("pgscan_kswapd=%ld pgscan_direct=%ld pgsteal_kswapd=%ld pgsteal_direct=%ld\n",
           field("/proc/vmstat", "pgscan_kswapd"), field("/proc/vmstat", "pgscan_direct"),
           field("/proc/vmstat", "pgsteal_kswapd"), field("/proc/vmstat", "pgsteal_direct"));
    printf("pgscan_file=%ld pgsteal_file=%ld pgscan_anon=%ld pgsteal_anon=%ld\n",
           field("/proc/vmstat", "pgscan_file"), field("/proc/vmstat", "pgsteal_file"),
           field("/proc/vmstat", "pgscan_anon"), field("/proc/vmstat", "pgsteal_anon"));
    printf("pgrefill=%ld workingset_refault_file=%ld workingset_activate_file=%ld\n",
           field("/proc/vmstat", "pgrefill"),
           field("/proc/vmstat", "workingset_refault_file"),
           field("/proc/vmstat", "workingset_activate_file"));
    printf("swaptotal_kb=%ld swapfree_kb=%ld pswpin=%ld pswpout=%ld\n",
           field("/proc/meminfo", "SwapTotal"), field("/proc/meminfo", "SwapFree"),
           field("/proc/vmstat", "pswpin"), field("/proc/vmstat", "pswpout"));
    long af, inf, aa, ia;
    lists(&af, &inf, &aa, &ia);
    printf("active_file_kb=%ld inactive_file_kb=%ld active_anon_kb=%ld inactive_anon_kb=%ld\n",
           af, inf, aa, ia);
    FILE *g = fopen("/sys/kernel/mm/lru_gen/enabled", "r");
    char v[32] = "none";
    if (g) { if (!fgets(v, sizeof v, g)) strcpy(v, "none"); fclose(g); }
    v[strcspn(v, "\n")] = 0;
    printf("lru_gen_enabled=%s swappiness=%ld min_free_kb=%ld\n", v,
           only("/proc/sys/vm/swappiness"), only("/proc/sys/vm/min_free_kbytes"));
    return 0;
  }

  long mib = argc > 2 ? atol(argv[2]) : 512;
  int classic = argc > 3 && strcmp(argv[3], "classic") == 0;
  if (classic) {                                    // 临时关掉多代 LRU，看经典的两条链
    FILE *g = fopen("/sys/kernel/mm/lru_gen/enabled", "r");
    if (g) { if (!fgets(lru_saved, sizeof lru_saved, g)) lru_saved[0] = 0; fclose(g); }
    FILE *w = fopen("/sys/kernel/mm/lru_gen/enabled", "w");
    if (!w) { printf("classic=unavailable\n"); return 2; }
    fputs("0", w);
    fclose(w);
    signal(SIGINT, on_signal);
    signal(SIGTERM, on_signal);
    atexit(lru_restore);
  }
  printf("mode=%s\n", classic ? "classic" : "mglru");
  size_t len = (size_t)mib << 20;
  char path[] = "/var/tmp/oc419-v4.XXXXXX";
  int fd = mkstemp(path);
  if (fd < 0) return 1;
  size_t bufsz = 1 << 20;
  char *buf = malloc(bufsz);
  memset(buf, 3, bufsz);
  for (size_t off = 0; off < len; off += bufsz)
    if (write(fd, buf, bufsz) != (ssize_t)bufsz) { unlink(path); return 1; }
  fsync(fd);
  posix_fadvise(fd, 0, 0, POSIX_FADV_DONTNEED);     // 从页缓存里没有这个文件开始
  sleep(1);

  long af0, if0, aa0, ia0, af1, if1, aa1, ia1;
  lists(&af0, &if0, &aa0, &ia0);
  double t0 = now();
  long got = sweep(fd, len, buf, bufsz);            // 第一遍：新读进来的页进不活跃链
  double t1 = now();
  lists(&af1, &if1, &aa1, &ia1);
  printf("pass1 mib=%ld ms=%.0f d_inactive_file_mib=%.0f d_active_file_mib=%.0f\n",
         got >> 20, (t1 - t0) / 1000, (if1 - if0) / 1024.0, (af1 - af0) / 1024.0);

  lists(&af0, &if0, &aa0, &ia0);
  t0 = now();
  sweep(fd, len, buf, bufsz);                       // 第二遍：又被用到，升到活跃链
  t1 = now();
  lists(&af1, &if1, &aa1, &ia1);
  printf("pass2 ms=%.0f d_inactive_file_mib=%.0f d_active_file_mib=%.0f\n",
         (t1 - t0) / 1000, (if1 - if0) / 1024.0, (af1 - af0) / 1024.0);

  lists(&af0, &if0, &aa0, &ia0);
  posix_fadvise(fd, 0, 0, POSIX_FADV_DONTNEED);     // 主动丢掉，两条链都该缩回去
  sleep(1);
  lists(&af1, &if1, &aa1, &ia1);
  printf("drop d_inactive_file_mib=%.0f d_active_file_mib=%.0f\n",
         (if1 - if0) / 1024.0, (af1 - af0) / 1024.0);

  free(buf);
  close(fd);
  unlink(path);
  return 0;
}
