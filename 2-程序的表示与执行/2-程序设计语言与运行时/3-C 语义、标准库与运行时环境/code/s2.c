/* 第 2 步：标准库的输入输出。实测三种缓冲模式和缓冲区大小各自带来多少次系统调用，
   以及一次 write 要花多少时间。
   cc -std=c11 -O1 -o s2 s2.c cnt.c      ./s2 */
#define _POSIX_C_SOURCE 200809L
#include "cnt.h"
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>

enum { LINES = 10, SIZE = 14, BULK = 4000 };   /* 10 行各 14 字节；大块测量写 4000 字节 */

static int mode;                /* _IOFBF / _IOLBF / _IONBF */
static int bufsize;             /* 0 表示不调用 setvbuf，用库自己选的缓冲区 */
static char room[8192];         /* setvbuf 用的缓冲区，必须比流活得久，所以是静态的 */

static void set_buffering(void) {
  if (bufsize) setvbuf(stdout, room, mode, (size_t)bufsize);
}

/* 三种写法的粒度不同：整行写、逐字符写。 */
static void by_line(void) {
  set_buffering();
  for (int i = 0; i < LINES; i++) printf("line %d of ten\n", i);
}

static void by_char(void) {
  set_buffering();
  for (int i = 0; i < LINES; i++)
    for (const char *p = "line _ of ten\n"; *p; p++) putchar(*p);
}

static void bulk(void) {
  set_buffering();
  for (int i = 0; i < BULK; i++) putchar('x');
}

static double now(void) {
  struct timespec t;
  clock_gettime(CLOCK_MONOTONIC, &t);
  return (double)t.tv_sec + 1e-9 * (double)t.tv_nsec;
}

/* 往 /dev/null 写 n 个字符，返回每个字符平均花掉的纳秒数。 */
static double cost_ns(int m, long n) {
  FILE *f = fopen("/dev/null", "w");
  setvbuf(f, NULL, m, m == _IONBF ? 0 : 4096);
  double t0 = now();
  for (long i = 0; i < n; i++) putc('x', f);
  fflush(f);
  double t1 = now();
  fclose(f);
  return (t1 - t0) * 1e9 / (double)n;
}

int main(void) {
  long bytes;
  struct { const char *name; int m; } modes[] = {
    { "full", _IOFBF }, { "line", _IOLBF }, { "none", _IONBF },
  };
  bufsize = 4096;
  for (int i = 0; i < 3; i++) {
    mode = modes[i].m;
    bufsize = modes[i].m == _IONBF ? 1 : 4096;    /* 无缓冲时 setvbuf 不看大小 */
    int a = count_writes(by_line, &bytes);
    int b = count_writes(by_char, NULL);
    printf("%s line=%d char=%d bytes=%ld\n", modes[i].name, a, b, bytes);
  }
  mode = _IOFBF;
  for (int s = 64; s <= 8192; s *= 4) {
    bufsize = s;
    printf("size=%d writes=%d ", s, count_writes(bulk, NULL));
  }
  bufsize = 0;
  printf("default=%d\n", count_writes(bulk, NULL));

  struct stat st;
  fstat(1, &st);
  printf("isatty=%d blksize=%ld\n", isatty(1), (long)st.st_blksize);

  double full = cost_ns(_IOFBF, 1000000), none = cost_ns(_IONBF, 1000000);
  printf("ns/byte full=%.0f none=%.0f ratio=%.0f\n", full, none, none / full);

  /* 格式化输出与文件读写：每个调用都返回一个要检查的计数，读到文件末尾时计数会变短。 */
  FILE *f = tmpfile();
  int put = fprintf(f, "%s %d %.3f\n", "pi", 3, 3.14159);
  rewind(f);
  char word[8];
  int i3;
  double x;
  int got = fscanf(f, "%7s %d %lf", word, &i3, &x);
  printf("fprintf=%d fscanf=%d word=%s int=%d double=%.3f\n", put, got, word, i3, x);
  rewind(f);
  char raw[64];
  size_t nr = fread(raw, 1, sizeof raw, f);     /* 请求 64 字节，文件里只有这么多 */
  printf("fread=%zu eof=%d err=%d\n", nr, feof(f) != 0, ferror(f) != 0);
  fclose(f);
  return 0;
}
