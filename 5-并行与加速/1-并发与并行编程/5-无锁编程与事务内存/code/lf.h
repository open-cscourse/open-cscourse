/* 本小节各步共用的工具：绑核、读时间戳计数器、延迟分位数，以及定时跑一段争用负载。 */
#ifndef LF_H
#define LF_H
#define _GNU_SOURCE
#include <pthread.h>
#include <sched.h>
#include <stdatomic.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#define TSC_MHZ 2200.224                 /* 本机时间戳计数器的频率，取自 /proc/cpuinfo */
#define MAXTHR 16
#define MAXSAMP (1 << 18)                /* 每条线程最多留下这么多个延迟样本 */

static inline uint64_t tsc(void) { return __builtin_ia32_rdtsc(); }

static inline double now_us(void) {
  struct timespec t;
  clock_gettime(CLOCK_MONOTONIC, &t);
  return (double)t.tv_sec * 1e6 + (double)t.tv_nsec / 1e3;
}

static inline void pin(int ncpu, int tid) {            /* 绑到前 ncpu 个逻辑处理器之一 */
  cpu_set_t s;
  CPU_ZERO(&s);
  CPU_SET(tid % ncpu, &s);
  pthread_setaffinity_np(pthread_self(), sizeof s, &s);
}

static inline uint64_t xorshift(uint64_t *s) {
  *s ^= *s << 13; *s ^= *s >> 7; *s ^= *s << 17;
  return *s;
}

typedef struct Ctx {
  int tid, ncpu;
  volatile int *stop;
  long ops, extra;                       /* 完成的操作数，以及各步自己关心的另一个计数 */
  uint32_t *lat;                         /* 每次操作花掉的周期数 */
  long nlat;
  uint64_t rng;
  void *priv;
} Ctx;

static void (*bench_op)(Ctx *);          /* 各步把自己的一次操作装在这里 */
static volatile int *bench_stop;         /* 到点了就置一，长时间的等待都要看着它 */

static void *bench_thread(void *a) {
  Ctx *c = a;
  pin(c->ncpu, c->tid);
  while (!*c->stop) {
    uint64_t t0 = tsc();
    bench_op(c);
    uint64_t d = tsc() - t0;
    if (c->nlat < MAXSAMP) c->lat[c->nlat++] = d > 0xffffffffu ? 0xffffffffu : (uint32_t)d;
    c->ops++;
  }
  return NULL;
}

static int cmp32(const void *a, const void *b) {
  uint32_t x = *(const uint32_t *)a, y = *(const uint32_t *)b;
  return x < y ? -1 : x > y;
}

/* 跑 ms 毫秒，打印每秒操作数与延迟的几个分位数（微秒），返回 extra 的总和。 */
static long run_bench(int nthr, int ncpu, int ms, Ctx *out) {
  static pthread_t th[MAXTHR];
  static Ctx ctx[MAXTHR];
  volatile int stop = 0;
  bench_stop = &stop;
  for (int i = 0; i < nthr; i++) {
    ctx[i] = (Ctx){ i, ncpu, &stop, 0, 0, malloc(MAXSAMP * sizeof(uint32_t)), 0,
                    0x9e3779b97f4a7c15ULL * (uint64_t)(i + 1), out ? out->priv : NULL };
    pthread_create(&th[i], NULL, bench_thread, &ctx[i]);
  }
  double t0 = now_us();
  struct timespec ts = { ms / 1000, (long)(ms % 1000) * 1000000L };
  nanosleep(&ts, NULL);
  stop = 1;
  for (int i = 0; i < nthr; i++) pthread_join(th[i], NULL);
  double el = now_us() - t0;

  long ops = 0, extra = 0, n = 0;
  static uint32_t all[MAXTHR * MAXSAMP];
  for (int i = 0; i < nthr; i++) {
    ops += ctx[i].ops; extra += ctx[i].extra;
    memcpy(all + n, ctx[i].lat, (size_t)ctx[i].nlat * sizeof(uint32_t));
    n += ctx[i].nlat;
    free(ctx[i].lat);
  }
  qsort(all, (size_t)n, sizeof(uint32_t), cmp32);
  long slow = 0;                                   /* 等了超过一毫秒的操作有多少次 */
  for (long i = n - 1; i >= 0 && all[i] / TSC_MHZ > 1000.0; i--) slow++;
  printf("Mops=%.2f p50=%.2f p99=%.2f p999=%.2f max=%.1f slow=%ld",
         (double)ops / el, all[n / 2] / TSC_MHZ, all[n - n / 100 - 1] / TSC_MHZ,
         all[n - n / 1000 - 1] / TSC_MHZ, all[n - 1] / TSC_MHZ, slow);
  return extra;
}
#endif
