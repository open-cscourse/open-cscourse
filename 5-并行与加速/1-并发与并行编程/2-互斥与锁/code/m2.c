/* 第 2 步：用一条原子指令做一个自旋锁，验证它正确，并量出它的代价。
   用法：./m2 <线程数> <每条线程的加解锁次数> */
#include "bench.h"

typedef struct { _Alignas(LINE) atomic_int state; } spin_t;

static void spin_lock(spin_t *l) {
  int want = 0;                  /* 期望锁是空闲的 */
  while (!atomic_compare_exchange_weak_explicit(
             &l->state, &want, 1,
             memory_order_acquire,
             memory_order_relaxed))
    want = 0;                    /* 失败时 want 已被写成实际值 */
}

static void spin_unlock(spin_t *l) {
  atomic_store_explicit(&l->state, 0, memory_order_release);
}

static spin_t lk;
static long shared;                            /* 被保护的不变量：它等于加解锁的总次数 */
static long per = 200000;
static int nth = 2;
static pthread_barrier_t gate;

static void *worker(void *a) {
  pin((int)(long)a);
  pthread_barrier_wait(&gate);
  for (long i = 0; i < per; i++) {
    spin_lock(&lk);
    shared++;
    spin_unlock(&lk);
  }
  return NULL;
}

int main(int argc, char **argv) {
  if (argc > 1) nth = atoi(argv[1]);
  if (argc > 2) per = atol(argv[2]);
  pthread_t t[MAXT];
  pthread_barrier_init(&gate, NULL, nth + 1);
  for (long i = 0; i < nth; i++) pthread_create(&t[i], NULL, worker, (void *)i);
  pthread_barrier_wait(&gate);
  double w0 = wall_us();
  uint64_t c0 = cycles();
  for (int i = 0; i < nth; i++) pthread_join(t[i], NULL);
  uint64_t c1 = cycles();
  double w1 = wall_us();
  long ops = (long)nth * per;
  printf("nth=%d ops=%ld sum=%ld cyc/op=%.1f Mops=%.2f\n",
         nth, ops, shared, (double)(c1 - c0) / (double)ops, (double)ops / (w1 - w0));
  return 0;
}
