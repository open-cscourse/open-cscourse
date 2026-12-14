/* 本小节各步共用的底座：一个有界队列的环形缓冲、计时函数和等待的统计量。
   这里只有数据搬运，没有任何同步，怎么等由各步自己决定。 */
#ifndef SYNC_H
#define SYNC_H
#ifndef _GNU_SOURCE
#define _GNU_SOURCE
#endif
#include <errno.h>
#include <pthread.h>
#include <semaphore.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

enum { CAP = 8 };                      /* 有界队列的容量 */

typedef struct {
  long buf[CAP];
  int head, tail, count;               /* 环形缓冲的读写位置与当前元素个数 */
  double t_notfull, t_notempty;        /* 队列上一次变成不满、不空的时刻 */
  long nwait_p, nwait_c;               /* 生产者、消费者各等了多少次 */
  double blocked_p, blocked_c;         /* 这些等待合计挡住了多少秒 */
  double delay_p, delay_c;             /* 条件成立之后又过了多久才真正动起来 */
  long requeue;                        /* 被唤醒之后发现条件仍不成立、只好再睡的次数 */
} Ring;

static inline double wall(void) {
  struct timespec t;
  clock_gettime(CLOCK_MONOTONIC, &t);
  return t.tv_sec + t.tv_nsec * 1e-9;
}

/* 本线程自己用掉的处理器时间，与墙上时间不同，被抢占的那段不计在内 */
static inline double tcpu(void) {
  struct timespec t;
  clock_gettime(CLOCK_THREAD_CPUTIME_ID, &t);
  return t.tv_sec + t.tv_nsec * 1e-9;
}

static inline double cpu(void) {
  struct timespec t;
  clock_gettime(CLOCK_PROCESS_CPUTIME_ID, &t);
  return t.tv_sec + t.tv_nsec * 1e-9;
}

static inline void push(Ring *r, long v) {    /* 调用者必须保证此刻队列不满 */
  r->buf[r->tail] = v;
  r->tail = (r->tail + 1) % CAP;
  if (r->count++ == 0) r->t_notempty = wall();
}

static inline long pop(Ring *r) {             /* 调用者必须保证此刻队列不空 */
  long v = r->buf[r->head];
  r->head = (r->head + 1) % CAP;
  if (r->count-- == CAP) r->t_notfull = wall();
  return v;
}

/* 消费者收下一个元素：校验它既不丢也不重、而且是按生产的次序到达的 */
typedef struct { long cnt, sum, disorder, last; double useful; } Check;
static inline void take(Check *c, long v) {
  if (v <= c->last) c->disorder++;
  c->last = v;
  c->cnt++;
  c->sum += v;
}
static inline void verdict(const Check *c, long n) {
  printf(" got=%ld want=%ld sum=%s disorder=%ld", c->cnt, n,
         c->sum == n * (n + 1) / 2 ? "ok" : "BAD", c->disorder);
}

/* 处理一个元素要做的那点正事：一条相互依赖的整数运算链，本机实测约 50 微秒。
   有了它，“处理器时间里有多少花在有效工作上”才有意义。 */
enum { WORK = 32000 };
static long sink;
static inline void work(Check *c) {
  double t0 = tcpu();
  long x = sink;
  for (int i = 0; i < WORK; i++) x = x * 1103515245 + 12345;
  sink = x;
  c->useful += tcpu() - t0;               // 按处理器时间计，这样“浪费”不会算成负数
}
#endif
