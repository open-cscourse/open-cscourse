// 第 5 步：工作集与颠簸。把一个子进程关进内存上限为 cap 的控制组里，让它在一片可调
// 大小的工作集上随机访问，量出缺页率与吞吐随工作集大小的变化。要 root。
// 用法：v5 <上限 MiB> <工作集 MiB…>
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/resource.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

#define CG "/sys/fs/cgroup/oc419ws"

static long PG;
static volatile long sink;

static double now(void) {
  struct timespec t;
  clock_gettime(CLOCK_MONOTONIC, &t);
  return t.tv_sec + t.tv_nsec / 1e9;
}

static int put(const char *path, const char *val) {
  FILE *f = fopen(path, "w");
  if (!f) return -1;
  int r = fputs(val, f) < 0 ? -1 : 0;
  return fclose(f) ? -1 : r;
}

static long get(const char *path, const char *key) {
  FILE *f = fopen(path, "r");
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
  if (argc < 3) { printf("usage: v5 <cap MiB> <ws MiB...>\n"); return 2; }
  long cap = atol(argv[1]);
  long biggest = 0;
  for (int i = 2; i < argc; i++) if (atol(argv[i]) > biggest) biggest = atol(argv[i]);

  char path[] = "/var/tmp/oc419-v5.XXXXXX";
  int fd = mkstemp(path);
  if (fd < 0) return 1;
  size_t flen = (size_t)biggest << 20;
  size_t bufsz = 1 << 20;
  char *buf = malloc(bufsz);
  for (size_t i = 0; i < bufsz; i++) buf[i] = (char)i;
  for (size_t off = 0; off < flen; off += bufsz)
    if (write(fd, buf, bufsz) != (ssize_t)bufsz) { unlink(path); return 1; }
  fsync(fd);
  free(buf);

  mkdir(CG, 0755);
  char s[64];
  snprintf(s, sizeof s, "%ld\n", cap << 20);
  if (put(CG "/memory.max", s) || put(CG "/memory.swap.max", "0\n")) {
    printf("cgroup=unavailable（要 root）\n");
    rmdir(CG);
    unlink(path);
    return 2;
  }
  printf("cap_mib=%ld file_mib=%ld page=%ld\n", cap, biggest, PG);

  for (int i = 2; i < argc; i++) {
    long wmib = atol(argv[i]);
    size_t wlen = (size_t)wmib << 20;
    long npage = (long)(wlen / PG);
    posix_fadvise(fd, 0, 0, POSIX_FADV_DONTNEED);   // 每一轮都从冷页缓存开始
    fflush(stdout);
    pid_t kid = fork();
    if (kid == 0) {
      char me[32];
      snprintf(me, sizeof me, "%d\n", getpid());
      if (put(CG "/cgroup.procs", me)) _exit(3);    // 把自己关进控制组
      char *m = mmap(NULL, wlen, PROT_READ, MAP_PRIVATE, fd, 0);
      if (m == MAP_FAILED) _exit(4);
      for (size_t off = 0; off < wlen; off += PG) sink = m[off];   // 先过一遍，装满内存
      unsigned long r = 1234567u + (unsigned long)wmib;
      long n = 0;
      double t0 = now(), t = t0;
      while (n < 20000 && t - t0 < 8.0) {           // 至多两万次访问或八秒，先到为准
        for (int k = 0; k < 200; k++) {
          r ^= r << 13; r ^= r >> 7; r ^= r << 17;
          sink = m[(size_t)(r % (unsigned long)npage) * PG];
          n++;
        }
        t = now();
      }
      struct rusage u;
      getrusage(RUSAGE_SELF, &u);
      printf("ws=%ld accesses=%ld sec=%.3f kaccess_per_s=%.1f major=%ld"
             " major_per_1k=%.1f\n",
             wmib, n, t - t0, n / (t - t0) / 1000.0, u.ru_majflt,
             1000.0 * (double)u.ru_majflt / (double)n);
      fflush(stdout);
      _exit(0);
    }
    int st;
    waitpid(kid, &st, 0);
    if (WEXITSTATUS(st)) printf("ws=%ld failed=%d\n", wmib, WEXITSTATUS(st));
  }
  FILE *pk = fopen(CG "/memory.peak", "r");
  long peak = 0;
  if (pk) { if (fscanf(pk, "%ld", &peak) != 1) peak = 0; fclose(pk); }
  printf("peak_mib=%ld oom_kill=%ld\n", peak >> 20, get(CG "/memory.events", "oom_kill"));
  rmdir(CG);
  close(fd);
  unlink(path);
  return 0;
}
