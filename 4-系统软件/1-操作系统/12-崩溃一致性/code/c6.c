// 第 6 步：到底什么才算落盘。在本机的真文件系统上量 write 返回与数据真正落盘之间差多少，
// fsync 与 fdatasync 各做了什么，再把本机 ext4 的日志模式读出来。
#define _GNU_SOURCE
#include <dirent.h>
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

enum { BLK = 4096, NOP = 300 };

static double now(void) {
  struct timespec t;
  clock_gettime(CLOCK_MONOTONIC, &t);
  return t.tv_sec + t.tv_nsec * 1e-9;
}

// 往文件里写 NOP 个 4 KiB 的块。sync 为 0 不同步，1 用 fdatasync，2 用 fsync；
// append 为 0 时反复改写同一个块，文件长度不变，于是元数据也不必跟着落盘。
static double bench(const char *dir, const char *name, int sync, int append) {
  char path[512], buf[BLK];
  snprintf(path, sizeof path, "%s/%s", dir, name);
  memset(buf, 'x', sizeof buf);
  int fd = open(path, O_RDWR | O_CREAT | O_TRUNC, 0644);
  if (fd < 0) { perror(path); exit(1); }
  if (!append && pwrite(fd, buf, BLK, 0) != BLK) { perror("pwrite"); exit(1); }
  fsync(fd);
  double t0 = now();
  for (int i = 0; i < NOP; i++) {
    off_t off = append ? (off_t)i * BLK : 0;
    if (pwrite(fd, buf, BLK, off) != BLK) { perror("pwrite"); exit(1); }
    if (sync == 1 && fdatasync(fd) < 0) { perror("fdatasync"); exit(1); }
    if (sync == 2 && fsync(fd) < 0) { perror("fsync"); exit(1); }
  }
  double dt = now() - t0;
  close(fd);
  unlink(path);
  return dt / NOP * 1e6;                 // 每次操作多少微秒
}

// 应用常用的“写临时文件再改名”式保存。safe 为真时按 fdatasync、rename、fsync(目录) 的次序做全，
// 为假时只写和改名——后者在崩溃之后可能既没有新内容也没有旧内容。
static double save(const char *dir, int safe) {
  char tmp[512], dst[512], buf[BLK];
  snprintf(tmp, sizeof tmp, "%s/save.tmp", dir);
  snprintf(dst, sizeof dst, "%s/save", dir);
  memset(buf, 's', sizeof buf);
  int dfd = open(dir, O_RDONLY | O_DIRECTORY);
  if (dfd < 0) { perror(dir); exit(1); }
  double t0 = now();
  for (int i = 0; i < 100; i++) {
    int fd = open(tmp, O_WRONLY | O_CREAT | O_TRUNC, 0644);
    if (fd < 0) { perror(tmp); exit(1); }
    if (pwrite(fd, buf, BLK, 0) != BLK) { perror("pwrite"); exit(1); }
    if (safe && fdatasync(fd) < 0) { perror("fdatasync"); exit(1); }
    close(fd);
    if (rename(tmp, dst) < 0) { perror("rename"); exit(1); }
    if (safe && fsync(dfd) < 0) { perror("fsync dir"); exit(1); }
  }
  double dt = now() - t0;
  close(dfd);
  unlink(dst);
  return dt / 100 * 1e6;
}

int main(int argc, char **argv) {
  const char *dir = argc > 1 ? argv[1] : ".";
  double plain = bench(dir, "a", 0, 1);
  double fdata = bench(dir, "b", 1, 1);
  double fsyn = bench(dir, "c", 2, 1);
  double over = bench(dir, "d", 1, 0);
  printf("plain us=%.1f mib_per_s=%.0f\n", plain, BLK / plain * 1e6 / (1024 * 1024));
  printf("fdatasync us=%.1f ratio=%.1f\n", fdata, fdata / plain);
  printf("fsync us=%.1f ratio=%.1f\n", fsyn, fsyn / plain);
  printf("overwrite_fdatasync us=%.1f ratio_to_append=%.2f\n", over, over / fdata);
  double quick = save(dir, 0), careful = save(dir, 1);
  printf("save quick_us=%.1f careful_us=%.1f ratio=%.1f\n", quick, careful, careful / quick);

  // 本机 ext4 的日志模式：内核把当前生效的挂载选项列在 /proc/fs/ext4/<设备>/options 里。
  DIR *d = opendir("/proc/fs/ext4");
  struct dirent *e;
  while (d && (e = readdir(d))) {
    if (e->d_name[0] == '.') continue;
    char p[512], line[256];
    snprintf(p, sizeof p, "/proc/fs/ext4/%s/options", e->d_name);
    FILE *f = fopen(p, "r");
    if (!f) continue;
    char data[256] = "?", commit[256] = "?";
    int csum = 0, barrier = 0;
    while (fgets(line, sizeof line, f)) {
      line[strcspn(line, "\n")] = 0;
      if (!strncmp(line, "data=", 5)) snprintf(data, sizeof data, "%s", line + 5);
      if (!strncmp(line, "commit=", 7)) snprintf(commit, sizeof commit, "%s", line + 7);
      if (!strcmp(line, "journal_checksum")) csum = 1;
      if (!strcmp(line, "barrier")) barrier = 1;
    }
    fclose(f);
    printf("ext4 dev=%s data=%s commit=%s journal_checksum=%d barrier=%d\n",
           e->d_name, data, commit, csum, barrier);
  }
  if (d) closedir(d);
  return 0;
}
