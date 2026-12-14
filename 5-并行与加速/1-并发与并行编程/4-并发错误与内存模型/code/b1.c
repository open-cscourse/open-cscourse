/* 第 1 步：给每个账户配一把锁，转账时先锁转出方、再锁转入方。两条线程方向相反，
   于是一条按 0、1 的次序取锁，另一条按 1、0，这就是最小的死锁。
   用法：b1 <每线程转账次数> <两次取锁之间插入的微秒数>
   程序自己带看门狗，1.5 秒没有进展就报告“确实卡住”并结束，不会真的挂住。 */
#include "bug.h"

static Acc acc[NACC];
static long nmove, gap;
static _Atomic long holding;             /* 此刻已经拿到第一把锁的线程数 */
static double t0;

static void report(int stuck) {
  printf("rounds=%ld stuck=%s holding=%ld secs=%.3f\n", atomic_load(&progress),
         stuck ? "yes" : "no", atomic_load(&holding), wall() - t0);
}

static void *mover(void *arg) {
  long id = (long)arg;
  int from = (int)(id % 2), to = 1 - from;
  for (long k = 0; k < nmove; k++) {
    pthread_mutex_lock(&acc[from].lk);               /* 先锁转出方 */
    atomic_fetch_add(&holding, 1);
    if (gap) usleep((useconds_t)gap);                /* 把“各自举着一把锁”的窗口撑开 */
    pthread_mutex_lock(&acc[to].lk);                 /* 再锁转入方，对方正握着它 */
    acc[from].bal -= 1;
    acc[to].bal += 1;
    pthread_mutex_unlock(&acc[to].lk);
    atomic_fetch_sub(&holding, 1);
    pthread_mutex_unlock(&acc[from].lk);
    atomic_fetch_add(&progress, 1);
  }
  return NULL;
}

int main(int argc, char **argv) {
  nmove = argc > 1 ? atol(argv[1]) : 100000;
  gap = argc > 2 ? atol(argv[2]) : 0;
  pthread_t t[2];
  for (int i = 0; i < NACC; i++) {
    acc[i].bal = INIT;
    pthread_mutex_init(&acc[i].lk, NULL);
  }
  t0 = wall();
  watch_start(1.5, report);
  for (long i = 0; i < 2; i++) pthread_create(&t[i], NULL, mover, (void *)i);
  for (int i = 0; i < 2; i++) pthread_join(t[i], NULL);
  watch_done();
  return 0;
}
