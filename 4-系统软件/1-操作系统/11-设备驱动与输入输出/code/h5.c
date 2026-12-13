/* 第 5 步在本机上的实验：同一组 open、read、write、lseek 落在普通文件、设备文件、
   管道与 /proc 上各是什么结果。全部是只读操作，写只写在给定的临时文件上。
   用法：h5 <临时文件> */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/sysmacros.h>
#include <time.h>
#include <unistd.h>

static void die(const char *m) { perror(m); exit(1); }

/* 主设备号对应哪一个驱动，答案在 /proc/devices 里。 */
static void driver_of(int chr, unsigned maj, char *out, size_t n) {
  FILE *f = fopen("/proc/devices", "r");
  char line[256];
  int in_chr = 0;
  snprintf(out, n, "没查到");
  if (!f) return;
  while (fgets(line, sizeof line, f)) {
    if (!strncmp(line, "Character", 9)) { in_chr = 1; continue; }
    if (!strncmp(line, "Block", 5)) { in_chr = 0; continue; }
    unsigned m;
    char name[64];
    if (sscanf(line, "%u %63s", &m, name) == 2 && m == maj && in_chr == chr) {
      snprintf(out, n, "%s", name);
      break;
    }
  }
  fclose(f);
}

/* 对一个描述符做同样的四件事，看它答应哪几件。 */
static void probe(const char *what, int fd) {
  char buf[64];
  ssize_t r = read(fd, buf, sizeof buf);
  int rerr = errno;
  off_t o = lseek(fd, 0, SEEK_CUR);
  int oerr = errno;
  printf("  %s：read 返回 %zd%s%s，lseek 返回 %ld%s%s\n", what, r,
         r < 0 ? "，错误是 " : "", r < 0 ? strerror(rerr) : "",
         (long)o, o < 0 ? "，错误是 " : "", o < 0 ? strerror(oerr) : "");
}

int main(int argc, char **argv) {
  if (argc < 2) { fprintf(stderr, "用法：h5 <临时文件>\n"); return 2; }
  const char *tmp = argv[1];

  int fd = open(tmp, O_RDWR | O_CREAT | O_TRUNC, 0600);
  if (fd < 0) die("建临时文件");
  if (write(fd, "0123456789abcdef", 16) != 16) die("写临时文件");
  lseek(fd, 0, SEEK_SET);

  int pipefd[2];
  if (pipe(pipefd)) die("建管道");
  if (write(pipefd[1], "hello", 5) != 5) die("写管道");

  int zero = open("/dev/zero", O_RDONLY);
  int up = open("/proc/uptime", O_RDONLY);
  if (zero < 0 || up < 0) die("打开设备文件或 /proc");

  puts("同一组系统调用落在四类对象上：");
  probe("普通文件", fd);
  probe("字符设备 /dev/zero", zero);
  probe("管道的读端", pipefd[0]);
  probe("伪文件 /proc/uptime", up);

  /* 设备文件自己不含数据，它只记下一对编号，内核凭这对编号找到驱动。 */
  puts("设备文件记下的是一对编号，不是内容：");
  const char *names[] = { "/dev/null", "/dev/zero", "/dev/urandom", "/dev/tty", "/dev/sda" };
  for (unsigned i = 0; i < sizeof names / sizeof names[0]; i++) {
    struct stat st;
    if (stat(names[i], &st)) { printf("  %-14s 打不开：%s\n", names[i], strerror(errno)); continue; }
    int chr = S_ISCHR(st.st_mode);
    char drv[64];
    driver_of(chr, major(st.st_rdev), drv, sizeof drv);
    printf("  %-14s %s，主设备号 %u 次设备号 %u，大小 %lld，驱动 %s\n", names[i],
           chr ? "字符设备" : S_ISBLK(st.st_mode) ? "块设备" : "别的",
           major(st.st_rdev), minor(st.st_rdev), (long long)st.st_size, drv);
  }

  /* 同一个主设备号下的几个次设备号走同一个驱动，行为却完全不同。 */
  char b1[8] = { 0 }, b2[8] = { 0 };
  int z = open("/dev/zero", O_RDONLY), u = open("/dev/urandom", O_RDONLY);
  if (read(z, b1, 8) != 8 || read(u, b2, 8) != 8) die("读 /dev/zero 或 /dev/urandom");
  int z0 = 1;
  for (int i = 0; i < 8; i++) if (b1[i]) z0 = 0;
  printf("  /dev/zero 读出来 %s，/dev/urandom 读出来 %02x%02x%02x%02x，两者主设备号相同\n",
         z0 ? "全是零" : "不全是零", (unsigned char)b2[0], (unsigned char)b2[1],
         (unsigned char)b2[2], (unsigned char)b2[3]);
  close(z);
  close(u);

  /* /proc 下的文件在被读的那一刻才生成内容。 */
  puts("/proc 下的内容是现算的：");
  struct stat us;
  if (stat("/proc/uptime", &us)) die("stat /proc/uptime");
  char a[64] = { 0 }, c[64] = { 0 };
  int u1 = open("/proc/uptime", O_RDONLY);
  ssize_t n1 = read(u1, a, sizeof a - 1);
  close(u1);
  struct timespec ts = { 0, 300 * 1000 * 1000 };
  nanosleep(&ts, 0);
  int u2 = open("/proc/uptime", O_RDONLY);
  ssize_t n2 = read(u2, c, sizeof c - 1);
  close(u2);
  a[strcspn(a, "\n")] = 0;
  c[strcspn(c, "\n")] = 0;
  printf("  stat 报出的大小是 %lld，两次 read 各返回 %zd 和 %zd 个字节\n",
         (long long)us.st_size, n1, n2);
  printf("  相隔 0.3 秒读到的是“%s”和“%s”，%s\n", a, c,
         strcmp(a, c) ? "内容变了" : "内容没变");

  /* 打开之后先等一会儿再读，读到的是读的那一刻的值，不是打开那一刻的值。 */
  int u3 = open("/proc/uptime", O_RDONLY);
  nanosleep(&ts, 0);
  char e[64] = { 0 };
  if (read(u3, e, sizeof e - 1) < 0) die("延后再读");
  close(u3);
  e[strcspn(e, "\n")] = 0;
  printf("  打开之后等 0.3 秒再读，读到“%s”，比上一次%s\n", e,
         atof(e) > atof(c) ? "更晚" : "没有更晚");

  /* 同一个进程打开的描述符，在 /proc 下也是一棵目录。 */
  char link[256], path[64];
  snprintf(path, sizeof path, "/proc/self/fd/%d", fd);
  ssize_t ln = readlink(path, link, sizeof link - 1);
  if (ln > 0) { link[ln] = 0; printf("  /proc/self/fd/%d 指向 %s\n", fd, link); }
  snprintf(path, sizeof path, "/proc/self/fd/%d", pipefd[0]);
  ln = readlink(path, link, sizeof link - 1);
  if (ln > 0) { link[ln] = 0; printf("  /proc/self/fd/%d 指向 %s\n", pipefd[0], link); }

  close(fd);
  close(zero);
  close(up);
  close(pipefd[0]);
  close(pipefd[1]);
  return 0;
}
