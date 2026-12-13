/* 多处理器上的调度。两件事：把任务搬到另一个核上要付多少钱，
   以及让内核自己安排与自己绑核的差别。
   用法：./mp bounce <工作集KiB> | ./mp place <秒> */
#define _GNU_SOURCE
#include <sched.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>
#include <pthread.h>

#define LAPS 200

static void pin(int cpu) {
  cpu_set_t s; CPU_ZERO(&s); CPU_SET(cpu, &s);
  if (sched_setaffinity(0, sizeof s, &s) < 0) { perror("setaffinity"); exit(1); }
}

static double wall(void) {
  struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t);
  return t.tv_sec + t.tv_nsec / 1e9;
}

static long my_sched(const char *key) {
  FILE *f = fopen("/proc/thread-self/sched", "r");
  char line[256]; long v = -1;
  if (!f) return -1;
  while (fgets(line, sizeof line, f))
    if (!strncmp(line, key, strlen(key))) { char *p = strrchr(line, ':'); if (p) v = atol(p + 1); break; }
  fclose(f);
  return v;
}

/* 一条把缓存行串成环的指针链，走一圈就把整个工作集摸一遍。
   下一个地址要等上一次的结果，处理器无法预取，每一步的时间就是一次访存的延迟。 */
static void **make_ring(long bytes) {
  long n = bytes / 64;
  void **m = aligned_alloc(64, (size_t)n * 64);
  long *idx = malloc((size_t)n * sizeof(long));
  for (long i = 0; i < n; i++) idx[i] = i;
  for (long i = n - 1; i > 0; i--) { long j = (long)(random() % (i + 1)), t = idx[i]; idx[i] = idx[j]; idx[j] = t; }
  for (long i = 0; i < n; i++) m[idx[i] * 8] = &m[idx[(i + 1) % n] * 8];
  free(idx);
  return m;
}

static void *volatile sink;                /* 不让编译器把指针追逐整段优化掉 */

static void lap(void **p, long n) {
  for (long i = 0; i < n; i++) p = (void **)*p;
  sink = p;
}

/* 先在 a 核上把整个工作集装进缓存，再搬到 b 核上，只计搬过去之后走完一圈的时间。
   b 与 a 是同一个物理核的两个超线程时缓存还在，b 在另一个物理核上就得全部重来。 */
static double after_move(long bytes, int a, int b) {
  void **ring = make_ring(bytes);
  long n = bytes / 64;
  double best = 1e9;
  for (int r = 0; r < LAPS; r++) {
    pin(a); lap(ring, n); lap(ring, n);     /* 在 a 核上走两圈，确保缓存是热的 */
    pin(b);                                 /* 搬家。系统调用返回时已经在 b 核上了 */
    double t0 = wall();
    lap(ring, n);
    double per = (wall() - t0) / n * 1e9;
    if (per < best) best = per;
  }
  free(ring);
  return best;
}

static volatile int stop;
static long done[16], migs[16];
static double nap;

/* 一条只管算的线程，退出前记下自己被内核搬过几次核 */
static void *hog(void *a) {
  long i = (long)a;
  volatile long c = 0;
  long m0 = my_sched("se.nr_migrations");
  while (!stop) {
    for (int k = 0; k < 20000; k++) c++;
    done[i] += 20000;
    if (nap > 0) { struct timespec ts = {0, (long)(nap * 1e9)}; nanosleep(&ts, NULL); }
  }
  migs[i] = my_sched("se.nr_migrations") - m0;
  return NULL;
}

/* 换核这个动作本身要多少钱：反复在两个核之间来回搬，与原地调用同一个系统调用相比 */
static double move_cost(int a, int b) {
  double best = 1e9;
  for (int r = 0; r < 200; r++) {
    double t0 = wall();
    for (int i = 0; i < 20; i++) pin(i % 2 ? b : a);
    double per = (wall() - t0) / 20 * 1e6;
    if (per < best) best = per;
  }
  return best;
}

int main(int argc, char **argv) {
  const char *m = argc > 1 ? argv[1] : "bounce";
  if (!strcmp(m, "bounce")) {
    long kib = argc > 2 ? atol(argv[2]) : 32;
    double stay = after_move(kib * 1024, 1, 1);
    double sib = after_move(kib * 1024, 1, 3);    /* 1 与 3 是同一个物理核的两个超线程 */
    double other = after_move(kib * 1024, 1, 0);  /* 0 在另一个物理核上 */
    printf("mode=bounce wss_kib=%ld stay_ns=%.2f sibling_ns=%.2f other_ns=%.2f "
           "ratio_sib=%.2f ratio_other=%.2f call_us=%.3f move_us=%.3f\n",
           kib, stay, sib, other, sib / stay, other / stay,
           move_cost(1, 1), move_cost(1, 0));
    return 0;
  }
  if (!strcmp(m, "place")) {
    int n = argc > 2 ? atoi(argv[2]) : 4;
    double secs = argc > 3 ? atof(argv[3]) : 2.0;
    nap = argc > 4 ? atof(argv[4]) : 0.0;        /* 每算一阵就睡一下，制造唤醒 */
    long tot[2] = {0, 0}, mig[2] = {0, 0};
    for (int mode = 0; mode < 2; mode++) {        /* 0 让内核自己安排，1 自己绑核 */
      pthread_t th[16];
      stop = 0;
      for (int i = 0; i < n; i++) { done[i] = 0; migs[i] = 0; }
      for (long i = 0; i < n; i++) pthread_create(&th[i], NULL, hog, (void *)i);
      if (mode == 1)
        for (int i = 0; i < n; i++) {
          cpu_set_t s; CPU_ZERO(&s); CPU_SET(i % 4, &s);
          pthread_setaffinity_np(th[i], sizeof s, &s);
        }
      double t0 = wall();
      while (wall() - t0 < secs) ;
      stop = 1;
      for (int i = 0; i < n; i++) pthread_join(th[i], NULL);
      for (int i = 0; i < n; i++) { tot[mode] += done[i]; mig[mode] += migs[i]; }
    }
    printf("mode=place n=%d nap_s=%.4f free_mops=%.1f pinned_mops=%.1f "
           "free_mig=%ld pinned_mig=%ld\n", n, nap,
           tot[0] / secs / 1e6, tot[1] / secs / 1e6, mig[0], mig[1]);
    return 0;
  }
  fprintf(stderr, "usage: mp bounce <kib> | mp place <secs>\n");
  return 2;
}
