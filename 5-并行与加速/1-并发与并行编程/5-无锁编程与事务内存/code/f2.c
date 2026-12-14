/* 第 2 步：用受控的时序把 ABA 造出来，再用带计数的指针修掉它。
   用法：f2 aba <reuse|defer|tag>   造一次 ABA，报告栈是否被改坏
         f2 bench <线程数> <可用处理器数> <毫秒>   带计数指针的无锁栈的吞吐 */
#include "lf.h"

typedef struct Node { _Atomic(struct Node *) next; long val; } Node;

/* 栈顶由指针和一个计数构成，一起放在 16 个字节里，用 cmpxchg16b 整体换。 */
typedef union { __int128 raw; struct { Node *ptr; unsigned long tag; } s; } Top;

static volatile __int128 topw;
static int tagged = 1;                             /* 为零时忽略计数，退化成普通的比较并交换 */
static atomic_long retries;

static Top load_top(void) {                        /* 16 个字节要一次读出来，否则可能读到半新半旧 */
  Top t;
  t.raw = __sync_val_compare_and_swap(&topw, (__int128)0, (__int128)0);
  return t;
}

static int cas_top(Top old, Top nw) {
  if (!tagged) nw.s.tag = old.s.tag;               /* 不带计数时，比较的只是指针 */
  return __sync_bool_compare_and_swap(&topw, old.raw, nw.raw);
}

static void push(Node *n) {
  for (;;) {
    Top old = load_top(), nw;
    atomic_store_explicit(&n->next, old.s.ptr, memory_order_relaxed);
    nw.s.ptr = n;
    nw.s.tag = old.s.tag + 1;
    if (cas_top(old, nw)) return;
    atomic_fetch_add_explicit(&retries, 1, memory_order_relaxed);
  }
}

static Node *pop(void) {
  for (;;) {
    Top old = load_top(), nw;
    if (!old.s.ptr) return NULL;
    nw.s.ptr = atomic_load_explicit(&old.s.ptr->next, memory_order_relaxed);
    nw.s.tag = old.s.tag + 1;
    if (cas_top(old, nw)) return old.s.ptr;
    atomic_fetch_add_explicit(&retries, 1, memory_order_relaxed);
  }
}

/* ---------- 受控时序的 ABA ---------- */

static pthread_barrier_t bar;
static Node *victim;                               /* T1 读到的那个栈顶 */
static Top saved;                                  /* T1 读到栈顶时看到的 16 个字节 */

static void *slow_pop(void *a) {                   /* T1：读完栈顶就“被抢占”，等 T2 做完再发出比较并交换 */
  (void)a;
  pin(4, 0);
  saved = load_top();
  victim = saved.s.ptr;
  Top nw;
  nw.s.ptr = atomic_load_explicit(&victim->next, memory_order_relaxed);
  nw.s.tag = saved.s.tag + 1;
  pthread_barrier_wait(&bar);                      /* 让 T2 在这里把栈改成同样的栈顶 */
  pthread_barrier_wait(&bar);
  long *r = malloc(sizeof(long));
  *r = cas_top(saved, nw);                         /* 比较并交换：指针没变，但栈已经不是原来那个栈 */
  if (!*r) pop();                                  /* 比较并交换失败就重试，这才是正确的弹栈 */
  return r;
}

static long walk(Node **seen, long cap) {          /* 顺着栈走一遍，返回结点个数，超过 cap 说明成了环 */
  long k = 0;
  for (Node *p = load_top().s.ptr; p; p = atomic_load_explicit(&p->next, memory_order_relaxed)) {
    if (k >= cap) return -1;
    seen[k++] = p;
  }
  return k;
}

static int do_aba(const char *how) {
  Node *a = calloc(1, sizeof(Node)), *b = calloc(1, sizeof(Node)), *c = calloc(1, sizeof(Node));
  a->val = 1; b->val = 2; c->val = 3;
  tagged = strcmp(how, "tag") == 0;
  topw = 0;
  push(c); push(b); push(a);                       /* 栈是 a -> b -> c */
  pthread_barrier_init(&bar, NULL, 2);
  pthread_t t;
  pthread_create(&t, NULL, slow_pop, NULL);
  pthread_barrier_wait(&bar);                      /* T1 已经读完栈顶，下面轮到 T2 */

  Node *x = pop(), *y = pop();                     /* 弹出 a 和 b，栈只剩 c */
  Node *back = x;
  if (strcmp(how, "reuse") == 0) {                 /* 把 a 还给分配器，再要一个，拿回同一个地址 */
    free(x);
    back = calloc(1, sizeof(Node));
    back->val = 9;
  }
  push(back);                                      /* 栈顶的地址又成了 a，栈却是 a -> c */
  int same = back == victim;
  pthread_barrier_wait(&bar);
  long *rc;
  pthread_join(t, (void **)&rc);
  int won = (int)*rc;
  free(rc);

  Node *seen[8];
  long k = walk(seen, 8);
  int bad = !(k == 1 && seen[0] == c);              /* T1 的弹栈若正确，剩下的应当只有 c */
  printf("aba mode=%s same_addr=%d cas_won=%d depth=%ld corrupt=%d top_is=%ld retries=%ld\n",
         how, same, won, k, bad, k > 0 ? seen[0]->val : -1, atomic_load(&retries));
  (void)y;
  return bad;
}

/* ---------- 带计数指针的吞吐 ---------- */

static Node pool[4096];

static void op(Ctx *c) {
  Node *n = pop();
  if (!n) { c->extra++; return; }
  push(n);
}

int main(int argc, char **argv) {
  if (argc > 2 && strcmp(argv[1], "aba") == 0) return do_aba(argv[2]) ? 0 : 0;
  int nthr = argc > 2 ? atoi(argv[2]) : 4, ncpu = argc > 3 ? atoi(argv[3]) : 4;
  int ms = argc > 4 ? atoi(argv[4]) : 300;
  topw = 0;
  for (int i = 0; i < 4096; i++) { pool[i].val = i; push(&pool[i]); }
  atomic_store(&retries, 0);
  bench_op = op;
  printf("tag thr=%d cpu=%d ", nthr, ncpu);
  long empty = run_bench(nthr, ncpu, ms, NULL);
  Node *seen[4100];
  printf(" empty=%ld retries=%ld nodes=%ld\n", empty, atomic_load(&retries), walk(seen, 4100));
  return 0;
}
