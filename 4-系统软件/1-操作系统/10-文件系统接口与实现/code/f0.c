// 第 0 步：看清描述符、打开文件记录与 inode 这三层各自是什么。
// 用法：f0 <一个可写的目录>。程序只在这个目录里建自己的临时文件，不碰别处。
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/statvfs.h>
#include <unistd.h>

static char dir[512];

static void die(const char *what) {
  perror(what);
  exit(1);
}

// 在工作目录里拼出一个文件名。
static const char *at(const char *name) {
  static char buf[600];
  snprintf(buf, sizeof buf, "%s/%s", dir, name);
  return buf;
}

// 两次 open 同一个文件得到两个独立的偏移，dup 出来的两个描述符共享同一个偏移。
static void offsets(void) {
  const char *p = at("abc");
  int fd = open(p, O_RDWR | O_CREAT | O_TRUNC, 0644);
  if (fd < 0) die("open");
  if (write(fd, "abcdef", 6) != 6) die("write");
  close(fd);

  int a = open(p, O_RDONLY), b = open(p, O_RDONLY);
  if (a < 0 || b < 0) die("open");
  char x[4] = { 0 }, y[4] = { 0 };
  if (read(a, x, 3) != 3 || read(b, y, 3) != 3) die("read");
  printf("twoopen a=%s b=%s a_off=%ld b_off=%ld\n", x, y,
         (long)lseek(a, 0, SEEK_CUR), (long)lseek(b, 0, SEEK_CUR));
  close(b);

  int c = dup(a);                        // 复制描述符，两者指向同一条打开文件记录
  memset(y, 0, sizeof y);
  if (read(c, y, 3) != 3) die("read");
  printf("dup c=%s a_off=%ld c_off=%ld\n", y, (long)lseek(a, 0, SEEK_CUR),
         (long)lseek(c, 0, SEEK_CUR));
  close(a);
  close(c);
  unlink(p);
}

// 删除一个仍被打开的文件：目录项立刻消失、链接数减到零，而数据要等最后一个描述符关掉才释放。
static void deleted_but_open(long mib) {
  const char *p = at("big");
  int fd = open(p, O_RDWR | O_CREAT | O_TRUNC, 0644);
  if (fd < 0) die("open");
  char *buf = calloc(1, 1 << 20);
  if (!buf) die("calloc");
  for (long i = 0; i < mib; i++)
    if (write(fd, buf, 1 << 20) != (1 << 20)) die("write");
  free(buf);
  if (fsync(fd) < 0) die("fsync");

  struct stat st;
  struct statvfs vs;
  if (fstat(fd, &st) < 0) die("fstat");
  if (statvfs(dir, &vs) < 0) die("statvfs");
  long long before = (long long)vs.f_bfree * vs.f_frsize;
  unsigned long nlink_before = (unsigned long)st.st_nlink;
  unsigned long long ino = (unsigned long long)st.st_ino;

  if (unlink(p) < 0) die("unlink");
  if (fstat(fd, &st) < 0) die("fstat");
  char probe[8] = { 0 };
  if (pread(fd, probe, 4, 0) != 4) die("pread");   // 名字没了，描述符照样读得到数据
  if (statvfs(dir, &vs) < 0) die("statvfs");
  long long opened = (long long)vs.f_bfree * vs.f_frsize;

  close(fd);
  if (statvfs(dir, &vs) < 0) die("statvfs");
  long long closed = (long long)vs.f_bfree * vs.f_frsize;

  printf("unlink ino=%llu nlink_before=%lu nlink_after=%lu size_after=%lld blocks_after=%lld"
         " read_after_unlink=ok exists=%d\n",
         ino, nlink_before, (unsigned long)st.st_nlink, (long long)st.st_size,
         (long long)st.st_blocks, access(p, F_OK) == 0);
  printf("space wrote_mib=%ld held_mib=%.1f freed_mib=%.1f\n", mib,
         (before - opened) / 1048576.0, (closed - opened) / 1048576.0);
}

int main(int argc, char **argv) {
  snprintf(dir, sizeof dir, "%s", argc > 1 ? argv[1] : ".");
  long mib = argc > 2 ? atol(argv[2]) : 64;
  offsets();
  deleted_but_open(mib);
  return 0;
}
