/* 第 1 步：把同一个栈改成比较并交换加重试循环的无锁栈。
   用法：f1 <线程数> <可用处理器数> <毫秒>。 */
#include "lf.h"

typedef struct Node { _Atomic(struct Node *) next; long val; } Node;

static Node pool[4096];
static _Atomic(Node *) top;
static atomic_long retries;

static void push(Node *n) {                        /* 压栈：接到当前栈顶后面，再换栈顶 */
  Node *old = atomic_load_explicit(&top, memory_order_relaxed);
  do {
    atomic_store_explicit(&n->next, old, memory_order_relaxed);
  } while (!atomic_compare_exchange_weak_explicit(
               &top, &old, n, memory_order_release, memory_order_relaxed));
}

static Node *pop(void) {                           /* 弹栈：读出栈顶与它的后继，再换栈顶 */
  Node *old = atomic_load_explicit(&top, memory_order_acquire);
  for (;;) {
    if (!old) return NULL;
    Node *next = atomic_load_explicit(&old->next, memory_order_relaxed);
    if (atomic_compare_exchange_weak_explicit(
            &top, &old, next, memory_order_acq_rel, memory_order_acquire))
      return old;
    atomic_fetch_add_explicit(&retries, 1, memory_order_relaxed);
  }
}

static void op(Ctx *c) {
  Node *n = pop();
  if (!n) { c->extra++; return; }
  push(n);
}

static long count(void) {
  long k = 0;
  for (Node *p = atomic_load(&top); p && k <= 4096;
       p = atomic_load_explicit(&p->next, memory_order_relaxed)) k++;
  return k;
}

int main(int argc, char **argv) {
  int nthr = argc > 1 ? atoi(argv[1]) : 4, ncpu = argc > 2 ? atoi(argv[2]) : 4;
  int ms = argc > 3 ? atoi(argv[3]) : 300;
  for (int i = 0; i < 4096; i++) { pool[i].val = i; push(&pool[i]); }
  atomic_store(&retries, 0);
  bench_op = op;
  printf("cas thr=%d cpu=%d ", nthr, ncpu);
  long empty = run_bench(nthr, ncpu, ms, NULL);
  printf(" empty=%ld retries=%ld nodes=%ld\n", empty, atomic_load(&retries), count());
  return 0;                                        /* 完整性只报告，不作为退出码 */
}
