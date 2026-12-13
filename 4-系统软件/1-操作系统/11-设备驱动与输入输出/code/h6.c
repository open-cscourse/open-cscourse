/* 第 6 步在本机上的观察：一批块设备请求对应多少次中断，以及空闲时中断都来自哪里。
   只读 /proc/interrupts 与给定的测试文件。用法：h6 <测试文件> */
#define _GNU_SOURCE
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

/* 把 /proc/interrupts 里名字含有 key 的几行加起来。该文件每行是一个中断号，
   后面各列是各个处理器上的计数，最后几列是控制器与设备名。 */
static long irq_sum(const char *key, int *lines) {
  FILE *f = fopen("/proc/interrupts", "r");
  char line[1024];
  long total = 0;
  if (lines) *lines = 0;
  if (!f) return -1;
  if (!fgets(line, sizeof line, f)) { fclose(f); return -1; }
  while (fgets(line, sizeof line, f)) {
    if (!strstr(line, key)) continue;
    char *p = strchr(line, ':');
    if (!p) continue;
    for (p++; *p;) {
      while (*p == ' ') p++;
      if (*p < '0' || *p > '9') break;
      total += strtol(p, &p, 10);
    }
    if (lines) (*lines)++;
  }
  fclose(f);
  return total;
}

static double now(void) {
  struct timespec t;
  clock_gettime(CLOCK_MONOTONIC, &t);
  return t.tv_sec + 1e-9 * t.tv_nsec;
}

int main(int argc, char **argv) {
  if (argc < 2) { fprintf(stderr, "用法：h6 <测试文件>\n"); return 2; }
  int fd = open(argv[1], O_RDONLY | O_DIRECT);
  if (fd < 0) { perror("按 O_DIRECT 打开"); return 1; }
  void *buf;
  if (posix_memalign(&buf, 4096, 4096)) return 1;

  int nl = 0;
  long before = irq_sum("request", &nl);
  double t0 = now();
  unsigned s = 1;
  int n = 256;
  for (int i = 0; i < n; i++) {
    s = s * 1103515245u + 12345u;
    if (pread(fd, buf, 4096, (long)((s >> 8) % 65536) * 4096) != 4096) { perror("pread"); return 1; }
  }
  double t1 = now();
  long after = irq_sum("request", 0);
  printf("磁盘的请求队列占 %d 条中断线；%d 次直接读用了 %.3f 秒，期间这些线上多了 %ld 次中断，每次请求 %.2f 次\n",
         nl, n, t1 - t0, after - before, (double)(after - before) / n);

  /* 空闲一秒，看中断都来自哪里。本机的网卡每个队列一条消息中断，分在不同处理器上。 */
  long t_before = irq_sum("Local timer", 0), n_before = irq_sum("input", &nl);
  struct timespec one = { 1, 0 };
  nanosleep(&one, 0);
  long t_after = irq_sum("Local timer", 0), n_after = irq_sum("input", 0);
  printf("空闲一秒：本地计时器中断 %ld 次，网卡收包队列的 %d 条中断线上共 %ld 次\n",
         t_after - t_before, nl, n_after - n_before);
  close(fd);
  free(buf);
  return 0;
}
