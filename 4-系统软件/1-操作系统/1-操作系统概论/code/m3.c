/* 第 3 步：同一组读写接口落在不同的对象上。echo 不问描述符背后是什么，
   只管写进去再读回来；四种对象都答应了它。 */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <pty.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <sys/socket.h>
#include <sys/stat.h>

/* 同一段读写代码，不问描述符背后是什么 */
static int echo(int wfd, int rfd, const char *msg) {
  char buf[64];
  if (write(wfd, msg, strlen(msg)) < 0) return -1;
  if (wfd == rfd) lseek(rfd, 0, SEEK_SET);     /* 普通文件要把读写位置倒回去 */
  ssize_t r = read(rfd, buf, sizeof buf - 1);
  if (r < 0) return -1;
  buf[r] = 0;
  return strcmp(buf, msg) == 0 ? (int)r : -2;
}

static const char *kind(int fd) {                /* 问内核这个描述符是什么 */
  struct stat st;
  if (fstat(fd, &st) < 0) return "?";
  if (S_ISREG(st.st_mode)) return "普通文件";
  if (S_ISFIFO(st.st_mode)) return "管道";
  if (S_ISSOCK(st.st_mode)) return "套接字";
  if (S_ISCHR(st.st_mode)) return "字符设备";
  return "其他";
}

int main(void) {
  char path[] = "/tmp/oc411.XXXXXX";
  int f = mkstemp(path);
  unlink(path);
  int p[2], s[2], m, slave;
  if (f < 0 || pipe(p) || socketpair(AF_UNIX, SOCK_STREAM, 0, s)
      || openpty(&m, &slave, NULL, NULL, NULL)) return 1;

  struct { const char *what; int w, r; } t[] = {
    { "磁盘上的文件", f, f },
    { "进程间的管道", p[1], p[0] },
    { "本机套接字", s[0], s[1] },
    { "终端设备", m, m },
  };
  for (unsigned i = 0; i < sizeof t / sizeof *t; i++)
    printf("%-14s 写端=%-8s 读端=%-8s 原样读回 %d 字节\n", t[i].what,
           kind(t[i].w), kind(t[i].r), echo(t[i].w, t[i].r, "hello"));

  int z = open("/dev/zero", O_RDONLY);
  char b[4] = { 1, 1, 1, 1 };
  ssize_t r = read(z, b, sizeof b);
  printf("%-14s 读端=%-8s 读回 %zd 字节，都是 %d\n", "/dev/zero", kind(z), r, b[0]);

  long a = lseek(f, 0, SEEK_CUR), c = lseek(p[0], 0, SEEK_CUR);
  printf("lseek 在文件上返回 %ld，在管道上返回 %ld errno=%d(%s)\n",
         a, c, errno, strerror(errno));
  return 0;
}
