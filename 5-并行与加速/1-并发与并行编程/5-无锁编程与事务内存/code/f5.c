/* 第 5 步：本机的硬件事务内存（Intel TSX 的 RTM 与 HLE），量提交率、中止原因与容量上限。
   用法：f5 probe                               查本机有没有，并试跑一个空事务
         f5 cap                                 一个事务最多能装下多少条缓存行
         f5 <shared|disjoint> <lock|htm|hle> <线程数> <毫秒>   同一个临界区的三种做法 */
#include "lf.h"
#include <immintrin.h>
#include <cpuid.h>
#include <sys/mman.h>

#define LINE 64
#define SLOTS 4096

static char arena[SLOTS * LINE] __attribute__((aligned(64)));
static atomic_int lk;
static long counter;                               /* shared 模式下大家都改的那个数 */

/* 统计量按线程分开放，各占一条缓存行，免得记账本身成了事务之间的冲突源。 */
typedef struct { long commit, abort, conflict, capacity, expl, retry, fallback; char pad[8]; } Tally;
static Tally tl[MAXTHR] __attribute__((aligned(64)));

static void lock(void) {
  while (atomic_exchange_explicit(&lk, 1, memory_order_acquire))
    while (atomic_load_explicit(&lk, memory_order_relaxed)) __builtin_ia32_pause();
}
static void unlock(void) { atomic_store_explicit(&lk, 0, memory_order_release); }

static void tally(Tally *t, unsigned st) {
  t->abort++;
  if (st & _XABORT_CONFLICT) t->conflict++;
  if (st & _XABORT_CAPACITY) t->capacity++;
  if (st & _XABORT_EXPLICIT) t->expl++;
  if (st & _XABORT_RETRY) t->retry++;
}

/* 开始一段临界区：先试几次事务，连着失败就退回去真的加锁。 */
static int tx_begin(Tally *t, int retry) {
  for (int i = 0; i < retry; i++) {
    while (atomic_load_explicit(&lk, memory_order_relaxed))
      __builtin_ia32_pause();                      /* 锁被人拿着，等它放开再试，否则必中止 */
    unsigned st = _xbegin();
    if (st == _XBEGIN_STARTED) {
      if (atomic_load_explicit(&lk, memory_order_relaxed)) _xabort(0xff);  /* 把锁读进读集合 */
      return 1;
    }
    tally(t, st);
  }
  t->fallback++;
  lock();
  return 0;
}

static void tx_end(Tally *t, int in_tx) {
  if (in_tx) { _xend(); t->commit++; }
  else unlock();
}

static int how, shared;                            /* 0 锁，1 事务，2 锁消除 */

static void op(Ctx *c) {
  long *p = shared ? &counter : (long *)(arena + (size_t)c->tid * LINE);
  if (how == 2) {                                  /* HLE：给加解锁加上前缀，硬件自己决定要不要真的加锁 */
    while (__atomic_exchange_n(&lk, 1, __ATOMIC_ACQUIRE | __ATOMIC_HLE_ACQUIRE))
      __builtin_ia32_pause();
    (*p)++;
    __atomic_store_n(&lk, 0, __ATOMIC_RELEASE | __ATOMIC_HLE_RELEASE);
    return;
  }
  if (how == 0) { lock(); (*p)++; unlock(); return; }
  Tally *t = &tl[c->tid];
  int in_tx = tx_begin(t, 8);
  (*p)++;
  tx_end(t, in_tx);
}

static int probe(void) {                           /* 查处理器特性标志，再真的跑一个事务 */
  unsigned a = 0, b = 0, cc = 0, d = 0;
  __get_cpuid_count(7, 0, &a, &b, &cc, &d);
  int hle = (b >> 4) & 1, rtm = (b >> 11) & 1;
  int ok = 0;
  if (rtm) {
    unsigned st = _xbegin();
    if (st == _XBEGIN_STARTED) { _xend(); ok = 1; }
  }
  printf("probe cpuid7_hle=%d cpuid7_rtm=%d commits_a_tx=%d\n", hle, rtm, ok);
  return ok;
}

/* 一个事务里写 k 条相邻的缓存行，看它还能不能提交。 */
static int try_lines(char *base, int k) {
  unsigned st = _xbegin();
  if (st != _XBEGIN_STARTED) { tally(&tl[0], st); return 0; }
  for (int i = 0; i < k; i++) *(long *)(base + (size_t)i * LINE) += 1;
  _xend();
  return 1;
}

static int commits_of(char *base, int k, int tries) {
  int good = 0;
  for (int t = 0; t < tries; t++) good += try_lines(base, k);
  return good;
}

static void capacity(void) {
  memset(arena, 1, sizeof arena);                  /* 先把页都碰出来，否则缺页本身就会中止事务 */
  int reliable = 0, never = 0;
  for (int k = 1; k <= SLOTS && !never; k = k < 16 ? k * 2 : k + 16) {
    int good = commits_of(arena, k, 200);
    if (good >= 198) reliable = k;
    if (good == 0) never = k;
  }
  printf("cap reliable_lines=%d reliable_bytes=%d never_lines=%d never_bytes=%d l1d_bytes=%d\n",
         reliable, reliable * LINE, never, never * LINE, 32 * 1024);
  char *cold = mmap(NULL, (size_t)SLOTS * LINE, PROT_READ | PROT_WRITE,
                    MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
  printf("cap cold_pages_commits=%d/200 warm_commits=%d/200\n",
         commits_of(cold, 8, 200), commits_of(arena, 8, 200));
  munmap(cold, (size_t)SLOTS * LINE);
}

/* 锁消除有没有真的发生：消除成功时，临界区里读到的锁变量仍然是空闲的。 */
static void elide(void) {
  long elided = 0, real = 0;
  for (int i = 0; i < 100000; i++) {
    while (__atomic_exchange_n(&lk, 1, __ATOMIC_ACQUIRE | __ATOMIC_HLE_ACQUIRE))
      __builtin_ia32_pause();
    if (__atomic_load_n(&lk, __ATOMIC_RELAXED) == 0) elided++; else real++;
    __atomic_store_n(&lk, 0, __ATOMIC_RELEASE | __ATOMIC_HLE_RELEASE);
  }
  printf("elide elided=%ld really_locked=%ld\n", elided, real);
}

int main(int argc, char **argv) {
  const char *what = argc > 1 ? argv[1] : "probe";
  if (strcmp(what, "probe") == 0) return probe() ? 0 : 0;
  if (strcmp(what, "elide") == 0) { probe(); elide(); return 0; }
  if (strcmp(what, "cap") == 0) { if (!probe()) return 0; capacity(); return 0; }
  const char *h = argc > 2 ? argv[2] : "htm";
  int nthr = argc > 3 ? atoi(argv[3]) : 4, ms = argc > 4 ? atoi(argv[4]) : 300;
  how = strcmp(h, "lock") == 0 ? 0 : strcmp(h, "htm") == 0 ? 1 : 2;
  shared = strcmp(what, "shared") == 0;
  if (how && !probe()) return 0;
  bench_op = op;
  printf("%s %s thr=%d ", what, h, nthr);
  run_bench(nthr, 4, ms, NULL);
  Tally a = { 0, 0, 0, 0, 0, 0, 0, { 0 } };
  for (int i = 0; i < nthr; i++) {
    a.commit += tl[i].commit; a.abort += tl[i].abort; a.conflict += tl[i].conflict;
    a.capacity += tl[i].capacity; a.expl += tl[i].expl; a.retry += tl[i].retry;
    a.fallback += tl[i].fallback;
  }
  printf(" commits=%ld aborts=%ld commit_rate=%.3f conflict=%ld capacity=%ld explicit=%ld"
         " retry=%ld fallback=%ld\n", a.commit, a.abort,
         a.commit + a.abort ? (double)a.commit / (double)(a.commit + a.abort) : 0.0,
         a.conflict, a.capacity, a.expl, a.retry, a.fallback);
  return 0;
}
