/* 本小节各步共用的底座：两个账户、计时、随机数，以及一个在程序卡住时负责报告并退出的
   看门狗。这里没有任何同步，谁在什么时候加锁由各步自己决定。 */
#ifndef BUG_H
#define BUG_H
#ifndef _GNU_SOURCE
#define _GNU_SOURCE
#endif
#include <errno.h>
#include <pthread.h>
#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

enum { NACC = 2, INIT = 1000000 };     /* 账户个数与每个账户的初始余额 */

/* 一个账户。整个结构撑到两个缓存块那么大并按缓存块对齐，免得两个账户挤在同一块里，
   把一致性协议的来回传递算到数据竞争头上。 */
typedef struct {
  long bal;
  pthread_mutex_t lk;
  char pad[128 - sizeof(long) - sizeof(pthread_mutex_t)];
} Acc __attribute__((aligned(64)));

static inline double wall(void) {
  struct timespec t;
  clock_gettime(CLOCK_MONOTONIC, &t);
  return t.tv_sec + t.tv_nsec * 1e-9;
}

/* 每条线程自己的随机数发生器，用于打乱退避的时长 */
static inline unsigned long xorshift(unsigned long *s) {
  *s ^= *s << 13;
  *s ^= *s >> 7;
  *s ^= *s << 17;
  return *s;
}

/* 看门狗：各步把已完成的轮数记在 progress 里，连续 limit 秒没有变化就认定卡住了，
   由看门狗线程打印结论并立刻结束进程，所以会死锁的那几步也不会真的挂住测试。 */
static _Atomic long progress;
static _Atomic int reported;
static double watch_limit = 1.5;
static void (*watch_report)(int stuck);

static void *watchdog(void *arg) {
  (void)arg;
  long seen = atomic_load(&progress);
  double quiet = wall();
  for (;;) {
    usleep(20000);
    long now = atomic_load(&progress);
    if (now != seen) { seen = now; quiet = wall(); continue; }
    if (wall() - quiet < watch_limit) continue;
    if (!atomic_exchange(&reported, 1)) watch_report(1);   /* 确实卡住了 */
    fflush(stdout);
    _exit(0);
  }
}

static inline void watch_start(double limit, void (*report)(int)) {
  pthread_t t;
  watch_limit = limit;
  watch_report = report;
  pthread_create(&t, NULL, watchdog, NULL);
  pthread_detach(t);
}

/* 正常跑完时由主线程调用，与看门狗抢同一个标志，两者只会有一个报告结论 */
static inline void watch_done(void) {
  if (!atomic_exchange(&reported, 1)) watch_report(0);
}
#endif
