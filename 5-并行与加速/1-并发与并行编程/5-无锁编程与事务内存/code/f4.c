/* 第 4 步：读多写少的链表，比较自旋锁、读写锁与读-复制-更新。
   用法：f4 <lock|rwlock|rcu|nogp> <线程数> <毫秒>
   一条写者反复替换表中的一个元素，其余线程反复遍历整张表并检查不变量 n == flags。 */
#include "lf.h"

#define NELEM 64
#define POISON (-7)

typedef struct Elem { _Atomic(struct Elem *) next; _Atomic long n, flags; } Elem;

static Elem arena[NELEM * 2];                      /* 表里 NELEM 个，另有同样多的备用 */
static _Atomic(Elem *) head;
static int mode, nthr;                             /* 0 自旋锁，1 读写锁，2 RCU，3 RCU 但不等宽限期 */
static atomic_long nread, nwrite, ntorn, gp_us_sum, gp_cnt;
static atomic_int lk;
static pthread_rwlock_t rw = PTHREAD_RWLOCK_INITIALIZER;
static _Atomic unsigned long quiesce[MAXTHR];      /* 读者每走完一遍表就把自己的计数加一 */

static void lock(void) {
  while (atomic_exchange_explicit(&lk, 1, memory_order_acquire))
    while (atomic_load_explicit(&lk, memory_order_relaxed)) __builtin_ia32_pause();
}
static void unlock(void) { atomic_store_explicit(&lk, 0, memory_order_release); }

/* 宽限期：记下各读者此刻的计数，等到每一个都变过一次，旧版本就再没有人看了。 */
static double synchronize(void) {
  unsigned long was[MAXTHR];
  double t0 = now_us();
  for (int i = 1; i < nthr; i++) was[i] = atomic_load_explicit(&quiesce[i], memory_order_acquire);
  for (int i = 1; i < nthr; i++)                   /* 0 号是写者自己，不必等 */
    while (atomic_load_explicit(&quiesce[i], memory_order_acquire) == was[i] && !*bench_stop)
      __builtin_ia32_pause();                      /* 读者都收摊了就不必再等 */
  return now_us() - t0;
}

static long traverse(void) {                       /* 走一遍表，返回看到几个坏掉的元素 */
  long bad = 0;
  for (Elem *e = atomic_load_explicit(&head, memory_order_acquire); e;
       e = atomic_load_explicit(&e->next, memory_order_acquire)) {
    long n = atomic_load_explicit(&e->n, memory_order_relaxed);
    long f = atomic_load_explicit(&e->flags, memory_order_relaxed);
    if (n != f || n == POISON) bad++;              /* 写者总是把两个字段写成一样的 */
  }
  return bad;
}

static void op(Ctx *c) {
  if (c->tid != 0) {                               /* 读者 */
    long bad;
    if (mode == 0) { lock(); bad = traverse(); unlock(); }
    else if (mode == 1) { pthread_rwlock_rdlock(&rw); bad = traverse(); pthread_rwlock_unlock(&rw); }
    else bad = traverse();                         /* RCU 的读者一个共享状态也不写 */
    atomic_fetch_add_explicit(&quiesce[c->tid], 1, memory_order_release);
    if (bad) atomic_fetch_add_explicit(&ntorn, bad, memory_order_relaxed);
    atomic_fetch_add_explicit(&nread, 1, memory_order_relaxed);
    return;
  }
  /* 写者：替换表头后面的第 k 个元素 */
  static int spare = NELEM, k;
  Elem *prev = atomic_load(&head);
  for (int i = 0; i < k % (NELEM - 2); i++) prev = atomic_load(&prev->next);
  Elem *old = atomic_load(&prev->next);
  Elem *fresh = &arena[spare];
  long v = ++k;
  if (mode == 0 || mode == 1) {
    if (mode == 0) lock(); else pthread_rwlock_wrlock(&rw);
    atomic_store(&old->n, v);                      /* 加锁时就地改，不必复制 */
    atomic_store(&old->flags, v);
    if (mode == 0) unlock(); else pthread_rwlock_unlock(&rw);
  } else {
    atomic_store_explicit(&fresh->n, v, memory_order_relaxed);        /* 复制一份改好 */
    atomic_store_explicit(&fresh->flags, v, memory_order_relaxed);
    atomic_store_explicit(&fresh->next, atomic_load(&old->next), memory_order_relaxed);
    atomic_store_explicit(&prev->next, fresh, memory_order_release);  /* 一次写发布整个新版本 */
    if (mode == 2) {
      double us = synchronize();                   /* 等所有旧读者离开 */
      atomic_fetch_add_explicit(&gp_us_sum, (long)(us * 1000), memory_order_relaxed);
      atomic_fetch_add_explicit(&gp_cnt, 1, memory_order_relaxed);
    }
    atomic_store(&old->n, POISON);                 /* “释放”旧版本：写进毒值再放回备用区 */
    atomic_store(&old->flags, POISON);
    spare = (int)(old - arena);
  }
  atomic_fetch_add_explicit(&nwrite, 1, memory_order_relaxed);
  c->extra++;
}

int main(int argc, char **argv) {
  const char *how = argc > 1 ? argv[1] : "rcu";
  nthr = argc > 2 ? atoi(argv[2]) : 4;
  int ms = argc > 3 ? atoi(argv[3]) : 300;
  mode = strcmp(how, "lock") == 0 ? 0 : strcmp(how, "rwlock") == 0 ? 1
       : strcmp(how, "rcu") == 0 ? 2 : 3;
  for (int i = NELEM - 1; i >= 0; i--) {
    atomic_store(&arena[i].n, i); atomic_store(&arena[i].flags, i);
    atomic_store(&arena[i].next, atomic_load(&head));
    atomic_store(&head, &arena[i]);
  }
  bench_op = op;
  printf("%s thr=%d ", how, nthr);
  run_bench(nthr, 4, ms, NULL);
  long gc = atomic_load(&gp_cnt);
  printf(" reads=%ld writes=%ld torn=%ld gp_us=%.2f\n",
         atomic_load(&nread), atomic_load(&nwrite), atomic_load(&ntorn),
         gc ? (double)atomic_load(&gp_us_sum) / 1000.0 / (double)gc : 0.0);
  return 0;
}
