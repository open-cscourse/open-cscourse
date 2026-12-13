/* 在本机 Linux 上实测调度器的行为。所有实验都把参与的进程绑在同一个核上，
   这样处理器就真的成了稀缺资源，分配比例才有意义。
   用法：./lin <模式> [参数…]，输出一行 键=值。 */
#define _GNU_SOURCE
#include <sched.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>
#include <sys/mman.h>
#include <sys/wait.h>

#define CPU 3                               /* 实验统一用这个核 */
#define MAXK 16

static double *res;                         /* 共享内存，子进程把结果写在这里 */

static void pin(int cpu) {
  cpu_set_t s; CPU_ZERO(&s); CPU_SET(cpu, &s);
  if (sched_setaffinity(0, sizeof s, &s) < 0) { perror("setaffinity"); exit(1); }
}

static double wall(void) {
  struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t);
  return t.tv_sec + t.tv_nsec / 1e9;
}

static double cputime(void) {
  struct timespec t; clock_gettime(CLOCK_PROCESS_CPUTIME_ID, &t);
  return t.tv_sec + t.tv_nsec / 1e9;
}

static void spin(double secs) {
  volatile long c = 0; double t0 = wall();
  while (wall() - t0 < secs) for (int k = 0; k < 4000; k++) c++;
}

/* /proc/self/schedstat 的三个数依次是在处理器上跑过的纳秒数、在就绪队列里等待的
   纳秒数（需要打开 sched_schedstats 才有效）和被分配过的时间片个数。 */
static void schedstat(long *ran, long *slices) {
  FILE *f = fopen("/proc/self/schedstat", "r");
  long a = 0, b = 0, c = 0;
  if (f) { if (fscanf(f, "%ld %ld %ld", &a, &b, &c) != 3) a = c = 0; fclose(f); }
  *ran = a; *slices = c;
}

static long sched_field(const char *key) {
  FILE *f = fopen("/proc/self/sched", "r");
  char line[256]; long v = -1;
  if (!f) return -1;
  while (fgets(line, sizeof line, f))
    if (!strncmp(line, key, strlen(key))) { char *p = strrchr(line, ':'); if (p) v = atol(p + 1); break; }
  fclose(f);
  return v;
}

/* 造 n 个绑在同一个核上的自旋进程，第 i 个的 nice 值由 nv[i] 给出。
   它们都是同一个父进程的子进程，因此在同一个会话里，nice 才比得出高下。 */
static void run_group(int n, const int *nv, const int *policy, double secs, int newsess) {
  for (int i = 0; i < n; i++) {
    pid_t p = fork();
    if (p == 0) {
      if (newsess) setsid();
      pin(CPU);
      if (nv[i]) { if (nice(nv[i]) < 0) { /* 普通用户只能调高 nice 值 */ } }
      if (policy && policy[i] == SCHED_IDLE) {
        struct sched_param sp = {0};
        if (sched_setscheduler(0, SCHED_IDLE, &sp) < 0) { perror("SCHED_IDLE"); _exit(1); }
      }
      long ran0, sl0, ran1, sl1;
      schedstat(&ran0, &sl0);
      spin(secs);
      schedstat(&ran1, &sl1);
      res[i] = cputime();
      res[MAXK + i] = (double)(sl1 - sl0);
      res[2 * MAXK + i] = (double)(ran1 - ran0) / 1e9;
      res[3 * MAXK + i] = (double)sched_field("se.load.weight");
      _exit(0);
    }
  }
  (void)secs;
  for (int i = 0; i < n; i++) wait(NULL);
}

int main(int argc, char **argv) {
  res = mmap(NULL, 4096 * 4, PROT_READ | PROT_WRITE, MAP_SHARED | MAP_ANONYMOUS, -1, 0);
  if (res == MAP_FAILED) { perror("mmap"); return 1; }
  const char *m = argc > 1 ? argv[1] : "share";

  if (!strcmp(m, "weight")) {               /* 权重表直接从内核的记账里读出来 */
    printf("cpus=%ld", sysconf(_SC_NPROCESSORS_ONLN));
    int nv[MAXK] = {0}, pol[MAXK] = {0};
    for (int d = 0; d <= 19; d += d < 5 ? 1 : 5) {
      nv[0] = d; run_group(1, nv, NULL, 0.001, 0);
      printf(" w%d=%.0f", d, res[3 * MAXK]);
    }
    pol[0] = SCHED_IDLE; nv[0] = 0;
    run_group(1, nv, pol, 0.001, 0);
    printf(" widle=%.0f\n", res[3 * MAXK]);
    return 0;
  }

  double secs = argc > 3 ? atof(argv[3]) : 2.0;
  if (!strcmp(m, "share") || !strcmp(m, "slice")) {
    int n = argc > 2 ? atoi(argv[2]) : 4, nv[MAXK] = {0};
    run_group(n, nv, NULL, secs, 0);
    double lo = 1e9, hi = 0, sum = 0, sl = 0, ran = 0;
    for (int i = 0; i < n; i++) {
      sum += res[i]; sl += res[MAXK + i]; ran += res[2 * MAXK + i];
      if (res[i] < lo) lo = res[i];
      if (res[i] > hi) hi = res[i];
    }
    printf("mode=%s n=%d wall_s=%.2f cpu_sum=%.3f lo=%.3f hi=%.3f spread=%.3f "
           "slices=%.0f slice_ms=%.3f\n", m, n, secs, sum, lo, hi, hi / lo, sl,
           sl > 0 ? ran / sl * 1000 : 0);
    return 0;
  }

  if (!strcmp(m, "nice") || !strcmp(m, "autogroup")) {
    int d = argc > 2 ? atoi(argv[2]) : 5;
    int nv[MAXK] = {0, d};
    run_group(2, nv, NULL, secs, !strcmp(m, "autogroup"));
    double pw = 1.0;
    for (int k = 0; k < d; k++) pw *= 1.25;
    printf("mode=%s d=%d cpu0=%.3f cpu1=%.3f ratio=%.3f want=%.3f\n",
           m, d, res[0], res[1], res[1] > 0 ? res[0] / res[1] : 0, pw);
    return 0;
  }

  if (!strcmp(m, "idle")) {                  /* 普通任务与 SCHED_IDLE 任务抢一个核 */
    int nv[MAXK] = {0, 0}, pol[MAXK] = {SCHED_OTHER, SCHED_IDLE};
    run_group(2, nv, pol, secs, 0);
    printf("mode=idle cpu_other=%.3f cpu_idle=%.3f ratio=%.1f w_other=%.0f w_idle=%.0f\n",
           res[0], res[1], res[1] > 0 ? res[0] / res[1] : 0, res[3 * MAXK], res[3 * MAXK + 1]);
    return 0;
  }

  fprintf(stderr, "usage: lin weight|share n s|slice n s|nice d s|autogroup d s|idle x s\n");
  return 2;
}
