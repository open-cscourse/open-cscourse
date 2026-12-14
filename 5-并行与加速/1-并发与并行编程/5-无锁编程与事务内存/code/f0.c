/* 第 0 步：用一把测试并设置自旋锁保护并发栈，量吞吐与延迟分布。
   用法：f0 <线程数> <可用处理器数> <毫秒>。处理器数取 1 时线程必被抢占。 */
#include "lf.h"

typedef struct Node { _Atomic(struct Node *) next; long val; } Node;

static Node pool[4096];
static Node *top;                                  /* 栈顶，只在持锁时访问 */
static atomic_int lk;

static void lock(void) {                           /* 5.1.2 的先测试再测试并设置自旋锁 */
  while (atomic_exchange_explicit(&lk, 1, memory_order_acquire))
    while (atomic_load_explicit(&lk, memory_order_relaxed))
      __builtin_ia32_pause();
}

static void unlock(void) { atomic_store_explicit(&lk, 0, memory_order_release); }

static void op(Ctx *c) {                           /* 一次操作是一次弹栈加一次压栈 */
  lock();
  Node *n = top;
  if (n) top = atomic_load_explicit(&n->next, memory_order_relaxed);
  unlock();
  if (!n) { c->extra++; return; }
  lock();
  atomic_store_explicit(&n->next, top, memory_order_relaxed);
  top = n;
  unlock();
}

static long count(void) {                          /* 栈里还剩多少个结点 */
  long k = 0;
  for (Node *p = top; p && k <= 4096; p = atomic_load_explicit(&p->next, memory_order_relaxed)) k++;
  return k;
}

int main(int argc, char **argv) {
  int nthr = argc > 1 ? atoi(argv[1]) : 4, ncpu = argc > 2 ? atoi(argv[2]) : 4;
  int ms = argc > 3 ? atoi(argv[3]) : 300;
  for (int i = 0; i < 4096; i++) {
    pool[i].val = i;
    atomic_store(&pool[i].next, top);
    top = &pool[i];
  }
  bench_op = op;
  printf("lock thr=%d cpu=%d ", nthr, ncpu);
  long empty = run_bench(nthr, ncpu, ms, NULL);
  printf(" empty=%ld nodes=%ld\n", empty, count());
  return count() == 4096 ? 0 : 1;
}
