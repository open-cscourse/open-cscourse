/* 第 4 步在本机上的实验：块设备请求的次序与大小各值多少。
   用法：h4 <测试文件> [块设备名]。文件不存在就先写出一个 256 MiB 的，
   全部读操作都加 O_DIRECT 或者先把页缓存请出去，不动任何真设备的内容。 */
#define _GNU_SOURCE
#include <fcntl.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

#define FILE_MiB 256
#define NBLK ((long)FILE_MiB * 1024 * 1024 / 4096)

static const char *devname = "sda";

static double now(void) {
  struct timespec t;
  clock_gettime(CLOCK_MONOTONIC, &t);
  return t.tv_sec + 1e-9 * t.tv_nsec;
}

static void die(const char *m) { perror(m); exit(1); }

/* 一个固定的线性同余发生器，保证每次跑的请求序列一样。 */
static unsigned rng_state = 1;
static long pick(void) { rng_state = rng_state * 1103515245u + 12345u; return (rng_state >> 8) % NBLK; }

/* /sys/block/<dev>/queue 下的一个属性 */
static void sysq(const char *attr, char *out, size_t n) {
  char path[256];
  snprintf(path, sizeof path, "/sys/block/%s/queue/%s", devname, attr);
  FILE *f = fopen(path, "r");
  out[0] = 0;
  if (!f) return;
  if (fgets(out, (int)n, f)) out[strcspn(out, "\n")] = 0;
  fclose(f);
}

/* /sys/block/<dev>/stat 的前三项：完成的读次数、被合并掉的读次数、读过的扇区数 */
struct devstat { long reads, merged, sectors; };
static void devstat_read(struct devstat *s) {
  char path[256];
  snprintf(path, sizeof path, "/sys/block/%s/stat", devname);
  FILE *f = fopen(path, "r");
  s->reads = s->merged = s->sectors = 0;
  if (!f) return;
  if (fscanf(f, "%ld %ld %ld", &s->reads, &s->merged, &s->sectors) != 3) s->reads = -1;
  fclose(f);
}

static int dfd;                       /* 带 O_DIRECT 打开的那个描述符 */
static int per_thread;
static void *randworker(void *arg) {
  void *buf;
  if (posix_memalign(&buf, 4096, 4096)) return 0;
  unsigned s = (unsigned)(long)arg * 2654435761u + 1;
  for (int i = 0; i < per_thread; i++) {
    s = s * 1103515245u + 12345u;
    if (pread(dfd, buf, 4096, (long)((s >> 8) % NBLK) * 4096) != 4096) perror("pread");
  }
  free(buf);
  return 0;
}

static int cmp_long(const void *a, const void *b) {
  long x = *(const long *)a, y = *(const long *)b;
  return x < y ? -1 : x > y;
}

/* 三种排序策略在同一串请求上各自让磁头走多远。单位是柱面，与具体的寻道曲线无关。 */
static long fcfs(const long *req, int n, long head) {
  long d = 0;
  for (int i = 0; i < n; i++) { d += labs(req[i] - head); head = req[i]; }
  return d;
}
static long sstf(const long *req, int n, long head) {
  int done[64] = { 0 };
  long d = 0;
  for (int k = 0; k < n; k++) {
    int best = -1;
    for (int i = 0; i < n; i++)
      if (!done[i] && (best < 0 || labs(req[i] - head) < labs(req[best] - head))) best = i;
    d += labs(req[best] - head);
    head = req[best];
    done[best] = 1;
  }
  return d;
}
static long scan(const long *req, int n, long head, long top, int circular) {
  long s[64], d = 0;
  memcpy(s, req, (size_t)n * sizeof s[0]);
  qsort(s, (size_t)n, sizeof s[0], cmp_long);
  long at = head;
  for (int i = 0; i < n; i++)                     /* 先往大的方向走到底 */
    if (s[i] >= head) { d += s[i] - at; at = s[i]; }
  if (circular) {                                 /* 循环扫描：走到尽头再跳回起点 */
    d += top - at + top;
    at = 0;
    for (int i = 0; i < n; i++) if (s[i] < head) { d += s[i] - at; at = s[i]; }
  } else {
    for (int i = n - 1; i >= 0; i--) if (s[i] < head) { d += at - s[i]; at = s[i]; }
  }
  return d;
}

int main(int argc, char **argv) {
  if (argc < 2) { fprintf(stderr, "用法：h4 <测试文件> [块设备名]\n"); return 2; }
  const char *path = argv[1];
  if (argc > 2) devname = argv[2];

  char rot[64], lbs[64], pbs[64], maxs[64], nrq[64], sched[128];
  sysq("rotational", rot, sizeof rot);
  sysq("logical_block_size", lbs, sizeof lbs);
  sysq("physical_block_size", pbs, sizeof pbs);
  sysq("max_sectors_kb", maxs, sizeof maxs);
  sysq("nr_requests", nrq, sizeof nrq);
  sysq("scheduler", sched, sizeof sched);
  printf("设备 %s：rotational=%s 逻辑块 %s 物理块 %s 单条请求上限 %s KiB 队列 %s 调度器 %s\n",
         devname, rot, lbs, pbs, maxs, nrq, sched);

  /* 需要的话先把测试文件写出来。 */
  if (access(path, R_OK)) {
    int fd = open(path, O_WRONLY | O_CREAT | O_TRUNC, 0600);
    if (fd < 0) die("创建测试文件");
    void *b;
    if (posix_memalign(&b, 4096, 1 << 20)) return 1;
    memset(b, 0x5a, 1 << 20);
    for (int i = 0; i < FILE_MiB; i++)
      if (write(fd, b, 1 << 20) != (1 << 20)) die("写测试文件");
    fsync(fd);
    close(fd);
    free(b);
  }

  dfd = open(path, O_RDONLY | O_DIRECT);
  if (dfd < 0) die("按 O_DIRECT 打开");
  void *buf;
  if (posix_memalign(&buf, 4096, 1 << 20)) return 1;

  /* 一、顺序与随机：同样大小的请求，位置不同代价差多少。 */
  int n = 256;
  double t0 = now();
  for (int i = 0; i < n; i++)
    if (pread(dfd, buf, 4096, (long)i * 4096) != 4096) die("顺序读");
  double t1 = now();
  rng_state = 1;
  for (int i = 0; i < n; i++)
    if (pread(dfd, buf, 4096, pick() * 4096) != 4096) die("随机读");
  double t2 = now();
  printf("直接读 %d 个 4 KiB 块：顺序 %.1f 微秒一次共 %.2f MiB/s，随机 %.1f 微秒一次共 %.2f MiB/s，差 %.2f 倍\n",
         n, 1e6 * (t1 - t0) / n, n * 4096.0 / (t1 - t0) / 1048576,
         1e6 * (t2 - t1) / n, n * 4096.0 / (t2 - t1) / 1048576, (t2 - t1) / (t1 - t0));

  /* 二、请求做大一点值多少：这就是合并相邻请求能拿到的收益。 */
  for (int k = 4; k <= 256; k *= 4) {
    size_t len = (size_t)k * 1024;
    int m = 128;
    double a = now();
    for (int i = 0; i < m; i++)
      if (pread(dfd, buf, len, (long)i * (long)len) != (long)len) die("大块顺序读");
    double b = now();
    printf("  一次读 %3d KiB，%d 次：%.1f 微秒一次，%.2f MiB/s\n",
           k, m, 1e6 * (b - a) / m, m * (double)len / (b - a) / 1048576);
  }

  /* 三、相邻与散开：同样 256 次读，到了设备上变成多少次请求。 */
  int fd = open(path, O_RDONLY);
  if (fd < 0) die("再打开一次");
  struct devstat s0, s1;
  posix_fadvise(fd, 0, 0, POSIX_FADV_DONTNEED);
  devstat_read(&s0);
  t0 = now();
  for (int i = 0; i < n; i++)
    if (pread(fd, buf, 4096, (long)i * 4096) != 4096) die("相邻读");
  t1 = now();
  devstat_read(&s1);
  long adj_reads = s1.reads - s0.reads, adj_sec = s1.sectors - s0.sectors;
  long adj_merged = s1.merged - s0.merged;
  double adj_t = t1 - t0;
  posix_fadvise(fd, 0, 0, POSIX_FADV_DONTNEED);
  rng_state = 7;
  devstat_read(&s0);
  t0 = now();
  for (int i = 0; i < n; i++)
    if (pread(fd, buf, 4096, pick() * 4096) != 4096) die("散开读");
  t1 = now();
  devstat_read(&s1);
  printf("缓冲读 %d 个块：相邻时设备上做了 %ld 次读、%ld 个扇区、耗时 %.3f 秒；"
         "散开时 %ld 次读、%ld 个扇区、耗时 %.3f 秒\n",
         n, adj_reads, adj_sec, adj_t, s1.reads - s0.reads, s1.sectors - s0.sectors, t1 - t0);
  printf("两次里块层自己合并掉的读请求分别是 %ld 次和 %ld 次\n", adj_merged, s1.merged - s0.merged);
  close(fd);

  /* 四、把一批随机请求按块号排序再下发，在没有磁头的设备上值多少。 */
  long un[128], so[128];
  rng_state = 99;
  for (int i = 0; i < 128; i++) { un[i] = pick(); so[i] = un[i]; }
  qsort(so, 128, sizeof so[0], cmp_long);
  double tu = 0, ts = 0;                          /* 两种次序轮流各做两轮，免得先后影响结果 */
  for (int round = 0; round < 2; round++) {
    t0 = now();
    for (int i = 0; i < 128; i++)
      if (pread(dfd, buf, 4096, un[i] * 4096) != 4096) die("乱序读");
    t1 = now();
    for (int i = 0; i < 128; i++)
      if (pread(dfd, buf, 4096, so[i] * 4096) != 4096) die("排序读");
    t2 = now();
    tu += t1 - t0;
    ts += t2 - t1;
  }
  printf("直接读 128 个随机块各两轮：乱序共 %.3f 秒，按块号排序共 %.3f 秒，排序省下 %.1f%%\n",
         tu, ts, 100.0 * (tu - ts) / tu);

  /* 五、队列深度：同时压几条请求下去，吞吐变不变。 */
  for (int d = 1; d <= 32; d *= 2) {
    per_thread = 256 / d;
    pthread_t th[32];
    double a = now();
    for (long i = 0; i < d; i++) pthread_create(&th[i], 0, randworker, (void *)i);
    for (int i = 0; i < d; i++) pthread_join(th[i], 0);
    double b = now();
    int done = per_thread * d;
    printf("  队列深度 %2d：%d 次随机读，%.1f 次每秒，%.0f 微秒一次\n",
           d, done, done / (b - a), 1e6 * (b - a) / done);
  }
  close(dfd);
  free(buf);

  /* 六、几种排序策略在同一串请求上让磁头走多远。柱面编号 0 到 999，磁头从 500 出发。 */
  long req[8] = { 740, 120, 530, 960, 305, 480, 85, 620 };
  printf("请求按到达次序是 740 120 530 960 305 480 85 620，磁头从 500 出发，总移动量：\n");
  printf("  先来先服务 %ld，最短寻道 %ld，电梯 %ld，循环扫描 %ld\n",
         fcfs(req, 8, 500), sstf(req, 8, 500), scan(req, 8, 500, 999, 0), scan(req, 8, 500, 999, 1));
  /* 饥饿要在请求不断到来的情形下才看得出来：远处有一个请求等着，
     每服务完一个，近处又来一个新的。最短寻道永远挑近的那个。 */
  long head = 500, far = 990, served = 0, far_served = -1;
  long queue[2] = { far, 501 };                   /* 远处一个，近处一个 */
  for (int round = 0; round < 1000; round++) {
    int pickk = labs(queue[0] - head) <= labs(queue[1] - head) ? 0 : 1;
    head = queue[pickk];
    served++;
    if (pickk == 0) { far_served = served; break; }
    queue[1] = 498 + (round % 5);                 /* 近处又来一个 */
  }
  if (far_served < 0)
    printf("最短寻道：服务了 %ld 个近处请求之后，990 柱面上那一个仍然没有被处理\n", served);
  else
    printf("最短寻道：990 柱面上那一个在第 %ld 次才被处理\n", far_served);
  return 0;
}
