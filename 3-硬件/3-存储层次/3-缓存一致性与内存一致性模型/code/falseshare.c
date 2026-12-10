// 在真实机器上测量伪共享。用法：./falseshare > falseshare.csv
// 两个线程分别固定在不同的核上，各自反复用原子操作递增自己的计数器，两个计数器相隔 d 字节。
// d 小于 64 时它们在同一个缓存块里，d 不小于 64 时在不同的块里，除此之外两种情形完全相同。
#define _GNU_SOURCE
#include <pthread.h>
#include <sched.h>
#include <stdatomic.h>
#include <stdint.h>
#include <stdio.h>
#include <time.h>

enum { ITER = 50000000, TRIALS = 5, CPU_A = 0, CPU_B = 1 };   // CPU_A 和 CPU_B 要选在不同的核上

static char area[256] __attribute__((aligned(64)));            // 从缓存块的起点开始

typedef struct { _Atomic uint64_t *counter; int cpu; } Job;

static void *worker(void *arg) {
  Job *j = arg;
  cpu_set_t set;
  CPU_ZERO(&set);
  CPU_SET(j->cpu, &set);
  pthread_setaffinity_np(pthread_self(), sizeof set, &set);
  for (long i = 0; i < ITER; i++) atomic_fetch_add_explicit(j->counter, 1, memory_order_relaxed);
  return NULL;
}

static double now_ns(void) {
  struct timespec t;
  clock_gettime(CLOCK_MONOTONIC, &t);
  return t.tv_sec * 1e9 + t.tv_nsec;
}

// 两个计数器相隔 d 字节时，每次递增平均花多少纳秒；取多次测量中最短的一次
static double measure(int d) {
  double best = 1e30;
  for (int t = 0; t < TRIALS; t++) {
    Job a = { (_Atomic uint64_t *)area, CPU_A }, b = { (_Atomic uint64_t *)(area + d), CPU_B };
    pthread_t ta, tb;
    double t0 = now_ns();
    pthread_create(&ta, NULL, worker, &a);
    pthread_create(&tb, NULL, worker, &b);
    pthread_join(ta, NULL);
    pthread_join(tb, NULL);
    double dt = (now_ns() - t0) / ITER;
    if (dt < best) best = dt;
  }
  return best;
}

int main(void) {
  printf("distance_bytes,ns_per_increment\n");
  int dist[] = { 8, 16, 32, 56, 64, 128 };
  for (int k = 0; k < 6; k++) {
    printf("%d,%.3f\n", dist[k], measure(dist[k]));
    fflush(stdout);
  }
  return 0;
}
