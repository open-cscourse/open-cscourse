// 第 6 步：回到本机，把前几步在镜像上做出来的东西逐个对到真文件系统上。
// 用法：f6 <一个可写的目录> [另一个文件系统上的目录]
#define _GNU_SOURCE
#include <dirent.h>
#include <errno.h>
#include <sys/inotify.h>
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>

static void die(const char *what) {
  perror(what);
  exit(1);
}

static char dir[512];

// 在工作目录里拼出一个路径。轮流用四个缓冲区，这样同时拿着几个路径也不会互相覆盖。
static const char *at(const char *name) {
  static char buf[4][700];
  static int k;
  k = (k + 1) % 4;
  snprintf(buf[k], sizeof buf[k], "%s/%s", dir, name);
  return buf[k];
}

static double now(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return ts.tv_sec + ts.tv_nsec / 1e9;
}

// 一个普通文件的 inode 号、链接数、占用的 512 字节块数，以及文件系统建议的读写粒度。
static void metadata(const char *other) {
  const char *p = at("m.txt");
  int fd = open(p, O_RDWR | O_CREAT | O_TRUNC, 0644);
  if (fd < 0) die("open");
  char page[4096];
  memset(page, 'x', sizeof page);
  if (write(fd, page, sizeof page) != sizeof page) die("write");
  if (fsync(fd) < 0) die("fsync");
  struct stat st;
  if (fstat(fd, &st) < 0) die("fstat");
  printf("stat ino=%llu nlink=%lu size=%lld blocks=%lld bytes=%lld blksize=%ld mode=%04o\n",
         (unsigned long long)st.st_ino, (unsigned long)st.st_nlink, (long long)st.st_size,
         (long long)st.st_blocks, (long long)st.st_blocks * 512, (long)st.st_blksize,
         (unsigned)(st.st_mode & 07777));

  const char *q = at("m.hard");
  unlink(q);
  if (link(p, q) < 0) die("link");
  struct stat s2;
  if (stat(q, &s2) < 0) die("stat");
  if (fstat(fd, &st) < 0) die("fstat");
  printf("hardlink same_ino=%d nlink=%lu\n", s2.st_ino == st.st_ino,
         (unsigned long)st.st_nlink);
  close(fd);

  const char *s = at("m.soft");
  unlink(s);
  if (symlink(p, s) < 0) die("symlink");
  if (lstat(s, &s2) < 0) die("lstat");
  printf("symlink lstat_size=%lld target_len=%zu is_link=%d\n", (long long)s2.st_size,
         strlen(p), S_ISLNK(s2.st_mode) != 0);

  // 硬链接只是目录里多一条指向同一个 inode 号的项，inode 号只在一个文件系统里有意义，
  // 所以跨文件系统做硬链接一定失败；符号链接存的是一个路径字符串，不受这个限制。
  if (other) {
    char cross[700];
    snprintf(cross, sizeof cross, "%s/m.cross", other);
    unlink(cross);
    struct stat a, b;
    int same_dev = stat(dir, &a) == 0 && stat(other, &b) == 0 && a.st_dev == b.st_dev;
    int rc = link(p, cross);
    printf("crossfs same_dev=%d link_rc=%d errno=%s symlink_rc=%d\n", same_dev, rc,
           rc < 0 ? (errno == EXDEV ? "EXDEV" : strerror(errno)) : "-",
           symlink(p, cross) == 0 ? 0 : -1);
    unlink(cross);
  }
  unlink(q);
  unlink(s);
  unlink(p);
}

// 稀疏文件：中间那一大段从来没有写过，文件系统就不给它分配块，
// 于是 st_size 报出来的“表观大小”远大于 st_blocks 算出来的真实占用。
static void sparse(long mib) {
  const char *p = at("sparse");
  int fd = open(p, O_RDWR | O_CREAT | O_TRUNC, 0644);
  if (fd < 0) die("open");
  if (lseek(fd, (off_t)mib << 20, SEEK_SET) < 0) die("lseek");
  if (write(fd, "x", 1) != 1) die("write");
  if (fsync(fd) < 0) die("fsync");
  struct stat st;
  if (fstat(fd, &st) < 0) die("fstat");
  printf("sparse apparent=%lld actual=%lld ratio=%.0f\n", (long long)st.st_size,
         (long long)st.st_blocks * 512,
         (double)st.st_size / ((double)st.st_blocks * 512 + 1));
  close(fd);
  unlink(p);
}

// 一个目录里放 n 个条目，量两件事：按名字查一项要多久，以及从头到尾列一遍要多久。
static void bigdir(int n) {
  char sub[600];
  snprintf(sub, sizeof sub, "%s/d%d", dir, n);
  mkdir(sub, 0755);
  char p[700];
  for (int i = 0; i < n; i++) {
    snprintf(p, sizeof p, "%s/entry-%08d", sub, i);
    int fd = open(p, O_WRONLY | O_CREAT, 0644);
    if (fd < 0) die("open");
    close(fd);
  }
  int probes = 4000;
  struct stat st;
  double t0 = now();
  for (int i = 0; i < probes; i++) {
    snprintf(p, sizeof p, "%s/entry-%08d", sub, (int)((long)i * 7919 % n));
    if (stat(p, &st) < 0) die("stat");
  }
  double lookup = (now() - t0) / probes * 1e9;
  t0 = now();
  DIR *d = opendir(sub);
  long cnt = 0;
  while (readdir(d)) cnt++;
  closedir(d);
  double scan = (now() - t0) * 1e6;
  printf("bigdir entries=%d lookup_ns=%.0f scan_us=%.0f scan_per_entry_ns=%.0f\n", n, lookup,
         scan, scan * 1000 / cnt);
  for (int i = 0; i < n; i++) {
    snprintf(p, sizeof p, "%s/entry-%08d", sub, i);
    unlink(p);
  }
  rmdir(sub);
}

// 页缓存：同一个文件读两遍，中间不动它。第一遍要真的去存储设备上取，
// 第二遍全部命中内存。posix_fadvise 的 DONTNEED 把这个文件的页从缓存里请出去，
// 这样第一遍才是真正的冷读。
static void pagecache(long mib) {
  const char *p = at("pc");
  int fd = open(p, O_RDWR | O_CREAT | O_TRUNC, 0644);
  if (fd < 0) die("open");
  char *buf = malloc(1 << 20);
  if (!buf) die("malloc");
  memset(buf, 'z', 1 << 20);
  for (long i = 0; i < mib; i++)
    if (write(fd, buf, 1 << 20) != (1 << 20)) die("write");
  if (fsync(fd) < 0) die("fsync");
  posix_fadvise(fd, 0, 0, POSIX_FADV_DONTNEED);
  double t[2];
  for (int pass = 0; pass < 2; pass++) {
    if (lseek(fd, 0, SEEK_SET) < 0) die("lseek");
    double t0 = now();
    for (long i = 0; i < mib; i++)
      if (read(fd, buf, 1 << 20) != (1 << 20)) die("read");
    t[pass] = now() - t0;
  }
  printf("pagecache mib=%ld cold_ms=%.1f warm_ms=%.1f cold_mibps=%.0f warm_mibps=%.0f"
         " speedup=%.1f\n",
         mib, t[0] * 1e3, t[1] * 1e3, mib / t[0], mib / t[1], t[0] / t[1]);
  free(buf);
  close(fd);
  unlink(p);
}

// 挂载把另一个设备上的目录树接到某个目录下。两个挂载点下的文件 st_dev 不同，
// 而每个文件系统的根目录都有一个固定的 inode 号，路径解析正是从它开始的。
static void mounted(const char *other) {
  struct stat a, b, r;
  if (stat(dir, &a) < 0 || stat("/", &r) < 0) die("stat");
  if (other && stat(other, &b) == 0)
    printf("mount dev_here=%lu dev_other=%lu root_ino=%llu same=%d\n", (unsigned long)a.st_dev,
           (unsigned long)b.st_dev, (unsigned long long)r.st_ino, a.st_dev == b.st_dev);
  else
    printf("mount dev_here=%lu root_ino=%llu\n", (unsigned long)a.st_dev,
           (unsigned long long)r.st_ino);
}

// 文件变化监控：与其隔一会儿把整个目录重新列一遍，不如让内核在事情发生时通知。
// inotify 把一个目录登记为观察对象，之后每读一次就拿到一批事件。
static void watch(void) {
  char sub[600];
  snprintf(sub, sizeof sub, "%s/w", dir);
  mkdir(sub, 0755);
  int ifd = inotify_init1(IN_NONBLOCK);
  if (ifd < 0) die("inotify_init1");
  int wd = inotify_add_watch(ifd, sub, IN_CREATE | IN_MODIFY | IN_DELETE);
  if (wd < 0) die("inotify_add_watch");
  char p[700];
  snprintf(p, sizeof p, "%s/x", sub);
  int fd = open(p, O_WRONLY | O_CREAT | O_TRUNC, 0644);
  if (fd < 0) die("open");
  if (write(fd, "hi", 2) != 2) die("write");
  close(fd);
  unlink(p);
  char ebuf[4096];
  ssize_t n = read(ifd, ebuf, sizeof ebuf);
  int create = 0, modify = 0, del = 0, cnt = 0;
  for (ssize_t off = 0; n > 0 && off < n;) {
    struct inotify_event *e = (struct inotify_event *)(ebuf + off);
    cnt++;
    create += (e->mask & IN_CREATE) != 0;
    modify += (e->mask & IN_MODIFY) != 0;
    del += (e->mask & IN_DELETE) != 0;
    off += (ssize_t)(sizeof *e + e->len);
  }
  close(ifd);
  rmdir(sub);
  printf("inotify events=%d create=%d modify=%d delete=%d reads=1 size=%zu\n", cnt, create,
         modify, del, sizeof(struct inotify_event));
}

int main(int argc, char **argv) {
  snprintf(dir, sizeof dir, "%s", argc > 1 ? argv[1] : ".");
  const char *other = argc > 2 ? argv[2] : NULL;
  metadata(other);
  sparse(64);
  mounted(other);
  watch();
  for (int n = 1000; n <= 16000; n *= 4) bigdir(n);
  pagecache(256);
  return 0;
}
