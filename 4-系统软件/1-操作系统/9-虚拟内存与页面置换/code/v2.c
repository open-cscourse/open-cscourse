// 第 2 步：内存映射文件。同一件事用读写系统调用和用映射各做一遍，数清系统调用次数、
// 拷贝次数和耗时；再用两个进程量出共享映射与私有映射的差别，以及修改何时落盘。
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

static long PG;

static double now(void) {
  struct timespec t;
  clock_gettime(CLOCK_MONOTONIC, &t);
  return t.tv_sec * 1e6 + t.tv_nsec / 1e3;
}

static long meminfo(const char *key) {              // /proc/meminfo 里的一项，单位 KiB
  FILE *f = fopen("/proc/meminfo", "r");
  char line[256];
  long v = -1;
  size_t k = strlen(key);
  while (f && fgets(line, sizeof line, f))
    if (strncmp(line, key, k) == 0 && line[k] == ':') { v = atol(line + k + 1); break; }
  if (f) fclose(f);
  return v;
}

static long sysctl_long(const char *path) {
  FILE *f = fopen(path, "r");
  long v = -1;
  if (f && fscanf(f, "%ld", &v) != 1) v = -1;
  if (f) fclose(f);
  return v;
}

int main(void) {
  PG = sysconf(_SC_PAGESIZE);
  char path[] = "/var/tmp/oc419-v2.XXXXXX";
  int fd = mkstemp(path);
  if (fd < 0) return 1;
  size_t len = (size_t)64 << 20;                    // 64 MiB
  size_t bufsz = 4096;
  char *buf = malloc(bufsz);
  for (size_t i = 0; i < bufsz; i++) buf[i] = (char)(i % 64);   // 一段可以核对的内容
  for (size_t off = 0; off < len; off += bufsz)
    if (write(fd, buf, bufsz) != (ssize_t)bufsz) return 1;
  fsync(fd);
  posix_fadvise(fd, 0, 0, POSIX_FADV_WILLNEED);     // 两种做法都在热页缓存上比，才公平
  printf("len_mib=%zu buf=%zu\n", len >> 20, bufsz);

  // 做法一：用 read 把文件搬进自己的缓冲区再算
  long sum = 0, calls = 0;
  lseek(fd, 0, SEEK_SET);
  double t0 = now();
  for (;;) {
    ssize_t k = read(fd, buf, bufsz);
    calls++;
    if (k <= 0) break;
    for (ssize_t i = 0; i < k; i++) sum += buf[i];
  }
  double t1 = now();
  printf("read_path syscalls=%ld copies_per_byte=1 sum=%ld ms=%.1f\n",
         calls, sum, (t1 - t0) / 1000);

  // 做法二：把文件映射进来直接算，内核页缓存里的那一份就是程序看到的那一份
  long sum2 = 0, calls2 = 0;
  t0 = now();
  char *m = mmap(NULL, len, PROT_READ, MAP_PRIVATE, fd, 0);
  calls2++;
  if (m == MAP_FAILED) return 1;
  for (size_t i = 0; i < len; i++) sum2 += m[i];
  munmap(m, len);
  calls2++;
  t1 = now();
  printf("mmap_path syscalls=%ld copies_per_byte=0 sum=%ld ms=%.1f\n",
         calls2, sum2, (t1 - t0) / 1000);
  free(buf);

  // 共享映射与私有映射：两个进程各看到什么，文件上又留下什么
  off_t spot = (off_t)PG * 100;
  for (int shared = 0; shared < 2; shared++) {
    int flag = shared ? MAP_SHARED : MAP_PRIVATE;
    char *s = mmap(NULL, (size_t)PG, PROT_READ | PROT_WRITE, flag, fd, spot);
    if (s == MAP_FAILED) return 1;
    s[0] = 77;                                      // 父进程先写一个字节
    fflush(stdout);
    pid_t kid = fork();
    if (kid == 0) {
      s[1] = 88;                                    // 子进程在同一片映射上写另一个字节
      _exit(0);
    }
    int st;
    waitpid(kid, &st, 0);
    char fromfile[2] = { 0, 0 };
    if (pread(fd, fromfile, 2, spot) != 2) return 1;  // 用读写系统调用看文件本身
    printf("%s parent_sees_child=%d file_byte0=%d file_byte1=%d\n",
           shared ? "shared " : "private", s[1], fromfile[0], fromfile[1]);
    munmap(s, (size_t)PG);
  }

  // 修改何时落盘：共享映射上写出来的脏页先留在内存里，msync 才逼它下去
  char *s = mmap(NULL, (size_t)PG * 4096, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
  if (s == MAP_FAILED) return 1;
  long d0 = meminfo("Dirty");
  for (size_t i = 0; i < 4096; i++) s[PG * i] = 9;  // 弄脏 16 MiB
  long d1 = meminfo("Dirty");
  t0 = now();
  msync(s, (size_t)PG * 4096, MS_SYNC);
  t1 = now();
  long d2 = meminfo("Dirty");
  printf("dirty_before_kb=%ld after_write_kb=%ld after_msync_kb=%ld msync_ms=%.1f\n",
         d0, d1, d2, (t1 - t0) / 1000);
  printf("writeback_centisecs=%ld expire_centisecs=%ld background_ratio=%ld\n",
         sysctl_long("/proc/sys/vm/dirty_writeback_centisecs"),
         sysctl_long("/proc/sys/vm/dirty_expire_centisecs"),
         sysctl_long("/proc/sys/vm/dirty_background_ratio"));
  munmap(s, (size_t)PG * 4096);

  // 把映射当共享内存用：同样是匿名映射，共享的那一份父子看见同一批物理页
  for (int shared = 0; shared < 2; shared++) {
    volatile long *c = mmap(NULL, (size_t)PG, PROT_READ | PROT_WRITE,
                            (shared ? MAP_SHARED : MAP_PRIVATE) | MAP_ANONYMOUS, -1, 0);
    if (c == (void *)MAP_FAILED) return 1;
    c[0] = 0;
    fflush(stdout);
    pid_t kid = fork();
    if (kid == 0) { c[0] = 12345; _exit(0); }
    int st;
    waitpid(kid, &st, 0);
    printf("anon_%s parent_sees=%ld\n", shared ? "shared " : "private", c[0]);
    munmap((void *)c, (size_t)PG);
  }

  close(fd);
  unlink(path);
  return 0;
}
