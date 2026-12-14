/* 第 3 步：让自旋别那么凶。五种等待方式在同一个争用负载上比吞吐与公平性。
   用法：./m3 <tas|ttas|backoff|ticket|mcs> <线程数> <毫秒数> */
#include "bench.h"

enum { TAS, TTAS, BACKOFF, TICKET, MCS };
static const char *names[] = { "tas", "ttas", "backoff", "ticket", "mcs" };

static _Alignas(LINE) atomic_int bit;                 /* 前三种共用的一位锁变量 */
static _Alignas(LINE) atomic_int next_ticket, serving;/* 排队号与叫号 */

typedef struct node {
  _Atomic(struct node *) next;
  atomic_int waiting;
  char pad[LINE - sizeof(void *) - sizeof(int)];
} node_t;
static _Alignas(LINE) _Atomic(node_t *) tail;
static _Alignas(LINE) node_t slot[MAXT];              /* 每条线程在自己的槽位上自旋 */

static int kind = TAS, nth = 4, ms = 300;

static void acquire(int id) {
  int zero;
  switch (kind) {
  case TAS:
    while (atomic_exchange_explicit(&bit, 1, memory_order_acquire))
      ;                                               /* 每次重试都写一遍缓存行 */
    return;
  case TTAS:
    for (;;) {
      while (atomic_load_explicit(&bit, memory_order_relaxed))
        __builtin_ia32_pause();  /* 先只读，读到空闲才去写 */
      if (!atomic_exchange_explicit(&bit, 1,
                                    memory_order_acquire))
        return;
    }
  case BACKOFF:
    for (int d = 1;; d = d < 1024 ? d * 2 : d) {
      if (!atomic_exchange_explicit(&bit, 1,
                                    memory_order_acquire))
        return;
      for (int i = 0; i < d; i++)
        __builtin_ia32_pause();  /* 抢不到就歇得更久一点 */
    }
  case TICKET: {
    int my = atomic_fetch_add_explicit(&next_ticket, 1,
                                       memory_order_relaxed);
    while (atomic_load_explicit(&serving,
                                memory_order_acquire) != my)
      __builtin_ia32_pause();    /* 按取号的先后进入 */
    return;
  }
  default: {                     /* MCS：每条线程在自己的槽位上自旋 */
    node_t *me = &slot[id];
    atomic_store_explicit(&me->next, NULL, memory_order_relaxed);
    node_t *pred = atomic_exchange_explicit(&tail, me,
                                            memory_order_acq_rel);
    if (!pred) return;
    atomic_store_explicit(&me->waiting, 1, memory_order_relaxed);
    atomic_store_explicit(&pred->next, me, memory_order_release);
    while (atomic_load_explicit(&me->waiting, memory_order_acquire))
      __builtin_ia32_pause();
    (void)zero;
    return;
  }
  }
}

static void release(int id) {
  switch (kind) {
  case TAS: case TTAS: case BACKOFF:
    atomic_store_explicit(&bit, 0, memory_order_release);
    return;
  case TICKET:
    atomic_store_explicit(&serving, atomic_load_explicit(&serving, memory_order_relaxed) + 1,
                          memory_order_release);
    return;
  default: {
    node_t *me = &slot[id], *succ = atomic_load_explicit(&me->next, memory_order_acquire);
    if (!succ) {
      node_t *expect = me;
      if (atomic_compare_exchange_strong_explicit(&tail, &expect, NULL,
                                                  memory_order_release, memory_order_relaxed))
        return;                                       /* 队里只有自己，摘掉队尾就走 */
      while (!(succ = atomic_load_explicit(&me->next, memory_order_acquire)))
        __builtin_ia32_pause();                       /* 后继正在挂上来，等它一下 */
    }
    atomic_store_explicit(&succ->waiting, 0, memory_order_release);  /* 只叫醒下一个 */
    return;
  }
  }
}

static atomic_int stop;
static long got[MAXT], handoffs;
static int last_owner = -1;
static long guarded;
static pthread_barrier_t gate;

static void *worker(void *a) {
  long id = (long)a;
  pin((int)id);
  pthread_barrier_wait(&gate);
  while (!atomic_load_explicit(&stop, memory_order_relaxed))
    for (int k = 0; k < 64; k++) {
      acquire((int)id);
      guarded++;
      got[id]++;
      if (last_owner != (int)id) { handoffs++; last_owner = (int)id; }
      release((int)id);
    }
  return NULL;
}

int main(int argc, char **argv) {
  if (argc > 1) for (int i = 0; i < 5; i++) if (!strcmp(argv[1], names[i])) kind = i;
  if (argc > 2) nth = atoi(argv[2]);
  if (argc > 3) ms = atoi(argv[3]);
  pthread_t t[MAXT];
  pthread_barrier_init(&gate, NULL, nth + 1);
  for (long i = 0; i < nth; i++) pthread_create(&t[i], NULL, worker, (void *)i);
  pthread_barrier_wait(&gate);
  double w0 = wall_us();
  nap_us((long)ms * 1000);
  atomic_store(&stop, 1);
  for (int i = 0; i < nth; i++) pthread_join(t[i], NULL);
  double w1 = wall_us();
  long ops = 0, lo = got[0], hi = got[0];
  for (int i = 0; i < nth; i++) { ops += got[i]; if (got[i] < lo) lo = got[i]; if (got[i] > hi) hi = got[i]; }
  printf("%s nth=%d ops=%ld sum=%ld Mops=%.2f min/max=%.2f run=%.2f\n",
         names[kind], nth, ops, guarded, (double)ops / (w1 - w0),
         (double)lo / (double)hi, (double)ops / (double)handoffs);
  return 0;
}
