/* 第 2 步：把死锁的四个必要条件逐条拿掉，每一种拿法都是一个能跑的版本。
   用法：b2 <naive|order|atonce|backoff|shared> <每线程转账次数>
     naive   原样不改，作为对照
     order   总是先锁编号小的账户，破循环等待
     atonce  在一把大门锁的保护下一次申请全部，破持有并等待
     backoff 第二把锁改用尝试加锁，失败就放掉第一把再重来，破不可抢占
     shared  余额改成原子变量，根本不需要互斥，破互斥
   同样带看门狗，卡住就报告而不是挂住。 */
#include "bug.h"

enum Fix { NAIVE, ORDER, ATONCE, BACKOFF, SHARED };
static int fix;
static long nmove;
static Acc acc[NACC];
static _Atomic long abal[NACC];          /* shared 版本用的原子余额 */
static pthread_mutex_t gate = PTHREAD_MUTEX_INITIALIZER;   /* atonce 版本的大门锁 */
static _Atomic long retries;             /* backoff 版本一共退回去重来了多少次 */
static double t0;
static const char *name;

static void report(int stuck) {
  long sum = 0;
  for (int i = 0; i < NACC; i++) sum += fix == SHARED ? atomic_load(&abal[i]) : acc[i].bal;
  double s = wall() - t0;
  printf("fix=%s rounds=%ld stuck=%s sum=%s retries=%ld secs=%.3f rate=%.0f\n",
         name, atomic_load(&progress), stuck ? "yes" : "no",
         sum == (long)NACC * INIT ? "ok" : "BAD", atomic_load(&retries), s,
         atomic_load(&progress) / s);
}

static void both(int from, int to) {     /* 两把锁都到手之后真正搬钱 */
  acc[from].bal -= 1;
  acc[to].bal += 1;
}

static void *mover(void *arg) {
  long id = (long)arg;
  int from = (int)(id % 2), to = 1 - from;
  int lo = from < to ? from : to, hi = from < to ? to : from;
  unsigned long seed = 0x9e3779b9UL * (unsigned long)(id + 1);
  for (long k = 0; k < nmove; k++) {
    switch (fix) {
    case NAIVE:                                     /* 各按各的方向取锁，等待可以成环 */
      pthread_mutex_lock(&acc[from].lk);
      pthread_mutex_lock(&acc[to].lk);
      both(from, to);
      pthread_mutex_unlock(&acc[to].lk);
      pthread_mutex_unlock(&acc[from].lk);
      break;
    case ORDER:                                     /* 两条线程取锁的次序从此一致 */
      pthread_mutex_lock(&acc[lo].lk);
      pthread_mutex_lock(&acc[hi].lk);
      both(from, to);
      pthread_mutex_unlock(&acc[hi].lk);
      pthread_mutex_unlock(&acc[lo].lk);
      break;
    case ATONCE:                                    /* 拿不齐就一把也不留下 */
      pthread_mutex_lock(&gate);
      pthread_mutex_lock(&acc[from].lk);
      pthread_mutex_lock(&acc[to].lk);
      pthread_mutex_unlock(&gate);
      both(from, to);
      pthread_mutex_unlock(&acc[to].lk);
      pthread_mutex_unlock(&acc[from].lk);
      break;
    case BACKOFF:                                   /* 第二把拿不到就放掉第一把重来 */
      for (;;) {
        pthread_mutex_lock(&acc[from].lk);
        if (pthread_mutex_trylock(&acc[to].lk) == 0) break;
        pthread_mutex_unlock(&acc[from].lk);
        atomic_fetch_add(&retries, 1);
        for (unsigned long d = xorshift(&seed) % 64; d; d--) sched_yield();
      }
      both(from, to);
      pthread_mutex_unlock(&acc[to].lk);
      pthread_mutex_unlock(&acc[from].lk);
      break;
    default:                                        /* 余额本身可共享，不必独占 */
      atomic_fetch_sub_explicit(&abal[from], 1, memory_order_relaxed);
      atomic_fetch_add_explicit(&abal[to], 1, memory_order_relaxed);
      break;
    }
    atomic_fetch_add(&progress, 1);
  }
  return NULL;
}

int main(int argc, char **argv) {
  name = argc > 1 ? argv[1] : "naive";
  nmove = argc > 2 ? atol(argv[2]) : 200000;
  const char *tab[] = { "naive", "order", "atonce", "backoff", "shared" };
  for (int i = 0; i < 5; i++) if (strcmp(name, tab[i]) == 0) fix = i;
  pthread_t t[2];
  for (int i = 0; i < NACC; i++) {
    acc[i].bal = INIT;
    atomic_store(&abal[i], INIT);
    pthread_mutex_init(&acc[i].lk, NULL);
  }
  t0 = wall();
  watch_start(1.5, report);
  for (long i = 0; i < 2; i++) pthread_create(&t[i], NULL, mover, (void *)i);
  for (int i = 0; i < 2; i++) pthread_join(t[i], NULL);
  watch_done();
  return 0;
}
