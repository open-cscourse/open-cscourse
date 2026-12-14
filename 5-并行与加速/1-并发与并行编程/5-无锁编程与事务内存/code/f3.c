/* 第 3 步：无锁栈上的安全内存回收，比较“立刻释放”、基于时代的回收与危险指针。
   用法：f3 <none|ebr|hp> <线程数> <毫秒> [读者卡住的微秒数]
   一半线程读栈顶，一半线程弹出一个结点并归还、再分配一个压进去。 */
#include "lf.h"
#include <unistd.h>

#define NPOOL 8192
#define RETCAP 1024
#define BATCH 64
#define POISON (-7L)

typedef struct Node { _Atomic(struct Node *) next; _Atomic long val; } Node;
typedef union { __int128 raw; struct { Node *ptr; unsigned long tag; } s; } Top;

static Node pool[NPOOL];
static volatile __int128 topw;
static int mode;                                   /* 0 立刻释放，1 基于时代，2 危险指针 */
static int nthr, stall_us;
static atomic_long torn, leaked, stuck_max, blocked;

typedef struct {
  Node *freelist[NPOOL]; int nfree;
  Node *retire[RETCAP]; unsigned long stamp[RETCAP]; int nret;
} Thr;
static Thr thr[MAXTHR];

static atomic_ulong gepoch;
static _Atomic unsigned long ann[MAXTHR];          /* 每条线程宣告自己看到的时代 */
static _Atomic(Node *) hazard[MAXTHR];             /* 每条线程此刻正在看的那个结点 */

static Top load_top(void) {
  Top t; t.raw = __sync_val_compare_and_swap(&topw, (__int128)0, (__int128)0); return t;
}

static void push(Node *n) {
  for (;;) {
    Top old = load_top(), nw;
    atomic_store_explicit(&n->next, old.s.ptr, memory_order_relaxed);
    nw.s.ptr = n; nw.s.tag = old.s.tag + 1;
    if (__sync_bool_compare_and_swap(&topw, old.raw, nw.raw)) return;
  }
}

static Node *pop(void) {
  for (;;) {
    Top old = load_top(), nw;
    if (!old.s.ptr) return NULL;
    nw.s.ptr = atomic_load_explicit(&old.s.ptr->next, memory_order_relaxed);
    nw.s.tag = old.s.tag + 1;
    if (__sync_bool_compare_and_swap(&topw, old.raw, nw.raw)) return old.s.ptr;
  }
}

/* 把结点真正还给分配器：先写进毒值，读者若还在看它就会发现。 */
static void recycle(Thr *t, Node *n) {
  atomic_store_explicit(&n->val, POISON, memory_order_relaxed);
  t->freelist[t->nfree++] = n;
}

static void reclaim(Thr *t) {
  if (mode == 1) {                                 /* 基于时代：最小的宣告值以前的都没人看了 */
    unsigned long min = atomic_load_explicit(&gepoch, memory_order_relaxed);
    for (int i = 0; i < nthr; i++) {
      unsigned long a = atomic_load_explicit(&ann[i], memory_order_acquire);
      if (a < min) min = a;
    }
    int k = 0;
    for (int i = 0; i < t->nret; i++)
      if (t->stamp[i] < min) recycle(t, t->retire[i]);
      else { t->retire[k] = t->retire[i]; t->stamp[k++] = t->stamp[i]; }
    t->nret = k;
    atomic_fetch_add_explicit(&gepoch, 1, memory_order_relaxed);
  } else if (mode == 2) {                          /* 危险指针：只有被别人指着的结点留下 */
    int k = 0;
    for (int i = 0; i < t->nret; i++) {
      int pinned = 0;
      for (int j = 0; j < nthr; j++)
        if (atomic_load_explicit(&hazard[j], memory_order_acquire) == t->retire[i]) pinned = 1;
      if (pinned) t->retire[k++] = t->retire[i];
      else recycle(t, t->retire[i]);
    }
    t->nret = k;
  }
}

/* 归还一个结点。延迟回收的队列每攒够 BATCH 个扫一遍，扫不掉的就是真正滞留的内存。 */
static void retire_node(Thr *t, Node *n) {
  if (mode == 0) { recycle(t, n); return; }        /* 立刻释放：读者可能还在看它 */
  for (long s = 0; t->nret >= RETCAP; s++) {       /* 队列满了，写者只能等读者离开 */
    reclaim(t);
    if (t->nret < RETCAP) { atomic_fetch_add_explicit(&blocked, 1, memory_order_relaxed); break; }
    if (s > 100000) { atomic_fetch_add_explicit(&leaked, 1, memory_order_relaxed); return; }
    __builtin_ia32_pause();
  }
  t->stamp[t->nret] = atomic_load_explicit(&gepoch, memory_order_relaxed);
  t->retire[t->nret++] = n;
  if (t->nret % BATCH == 0) {
    reclaim(t);
    long m = atomic_load_explicit(&stuck_max, memory_order_relaxed);
    if (t->nret > m) atomic_store_explicit(&stuck_max, t->nret, memory_order_relaxed);
  }
}

static void op(Ctx *c) {
  Thr *t = &thr[c->tid];
  if (c->tid % 2 == 0) {                           /* 读者：看一眼栈顶的值 */
    long v;
    if (mode == 2) {
      Node *p;
      do {
        p = load_top().s.ptr;
        atomic_store_explicit(&hazard[c->tid], p, memory_order_seq_cst);
      } while (p != load_top().s.ptr);             /* 发布之后再确认一次它还在栈上 */
      if (!p) { atomic_store_explicit(&hazard[c->tid], NULL, memory_order_release); return; }
      if (stall_us && c->tid == 0) usleep((useconds_t)stall_us);
      v = atomic_load_explicit(&p->val, memory_order_relaxed);
      atomic_store_explicit(&hazard[c->tid], NULL, memory_order_release);
    } else {
      if (mode == 1) {
        atomic_store_explicit(&ann[c->tid], atomic_load_explicit(&gepoch, memory_order_relaxed),
                              memory_order_seq_cst);
      }
      Node *p = load_top().s.ptr;
      if (!p) { atomic_store_explicit(&ann[c->tid], ~0UL, memory_order_release); return; }
      if (stall_us && c->tid == 0) usleep((useconds_t)stall_us);
      v = atomic_load_explicit(&p->val, memory_order_relaxed);
      atomic_store_explicit(&ann[c->tid], ~0UL, memory_order_release);
    }
    if (v == POISON) atomic_fetch_add_explicit(&torn, 1, memory_order_relaxed);
    return;
  }
  Node *n = pop();                                 /* 写者：弹出一个归还，再分配一个压进去 */
  if (n) retire_node(t, n);
  if (!t->nfree) reclaim(t);
  if (!t->nfree) { c->extra++; return; }
  Node *m = t->freelist[--t->nfree];
  atomic_store_explicit(&m->val, (long)c->tid, memory_order_relaxed);
  push(m);
}

int main(int argc, char **argv) {
  const char *how = argc > 1 ? argv[1] : "ebr";
  nthr = argc > 2 ? atoi(argv[2]) : 4;
  int ms = argc > 3 ? atoi(argv[3]) : 300;
  stall_us = argc > 4 ? atoi(argv[4]) : 0;
  mode = strcmp(how, "none") == 0 ? 0 : strcmp(how, "ebr") == 0 ? 1 : 2;
  for (int i = 0; i < MAXTHR; i++) atomic_store(&ann[i], ~0UL);
  topw = 0;
  for (int i = 0; i < 256; i++) { atomic_store(&pool[i].val, i); push(&pool[i]); }
  int per = (NPOOL - 256) / (nthr > 0 ? nthr : 1);  /* 前 256 个结点先摆进栈，其余按线程分 */
  for (int i = 0; i < nthr; i++)
    for (int j = 0; j < per; j++) thr[i].freelist[thr[i].nfree++] = &pool[256 + i * per + j];
  bench_op = op;
  printf("%s thr=%d stall=%d ", how, nthr, stall_us);
  run_bench(nthr, 4, ms, NULL);
  printf(" torn=%ld batch=%d stuck=%ld blocked=%ld leaked=%ld\n",
         atomic_load(&torn), BATCH, atomic_load(&stuck_max),
         atomic_load(&blocked), atomic_load(&leaked));
  return 0;
}
