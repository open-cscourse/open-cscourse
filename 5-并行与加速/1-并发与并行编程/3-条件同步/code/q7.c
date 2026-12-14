/* 第 5 步之三：自己实现一个屏障，看它在多轮复用时怎么坏掉，以及怎么修。
   用法：./q7 <naive|sense|posix> [线程数] [轮数]
   naive 用“计数清零”作为放行条件，sense 每轮翻转一个标志，posix 用 pthread_barrier */
#include "sync.h"
#include <stdatomic.h>

typedef struct {
  pthread_mutex_t lk;
  pthread_cond_t cv;
  int n, count, sense;
} Bar;

static Bar bar;
static pthread_barrier_t pbar;
static int NT = 4, mode;                     /* 0 naive, 1 sense, 2 posix */
static long R = 200000;
static atomic_long exits;      /* 走出屏障的线程人次，看进度用 */

static void bar_init(Bar *b, int n) {
  pthread_mutex_init(&b->lk, NULL);
  pthread_cond_init(&b->cv, NULL);
  b->n = n;
  b->count = 0;
  b->sense = 0;
}

static void bar_wait_naive(Bar *b) {
  pthread_mutex_lock(&b->lk);
  if (++b->count == b->n) {
    b->count = 0;                            // 清零就是放行的信号
    pthread_cond_broadcast(&b->cv);
  } else {
    while (b->count != 0)                    // 下一轮有人先到并把 count 加回 1，这里就永远等下去
      pthread_cond_wait(&b->cv, &b->lk);
  }
  pthread_mutex_unlock(&b->lk);
}

static void bar_wait_sense(Bar *b) {
  pthread_mutex_lock(&b->lk);
  int s = !b->sense;                         // 本轮要等的标志值，每轮与上一轮相反
  if (++b->count == b->n) {
    b->count = 0;
    b->sense = s;                            // 只有这一句才放行，与 count 无关
    pthread_cond_broadcast(&b->cv);
  } else {
    while (b->sense != s) pthread_cond_wait(&b->cv, &b->lk);
  }
  pthread_mutex_unlock(&b->lk);
}

static void *worker(void *a) {
  (void)a;
  for (long k = 0; k < R; k++) {
    if (mode == 0) bar_wait_naive(&bar);
    else if (mode == 1) bar_wait_sense(&bar);
    else pthread_barrier_wait(&pbar);
    atomic_fetch_add(&exits, 1);
  }
  return NULL;
}

int main(int argc, char **argv) {
  const char *m = argc > 1 ? argv[1] : "sense";
  mode = !strcmp(m, "naive") ? 0 : !strcmp(m, "sense") ? 1 : 2;
  if (argc > 2) NT = atoi(argv[2]);
  if (argc > 3) R = atol(argv[3]);
  bar_init(&bar, NT);
  pthread_barrier_init(&pbar, NULL, (unsigned)NT);

  pthread_t th[32];
  double w0 = wall(), c0 = cpu();
  for (int i = 0; i < NT; i++) pthread_create(&th[i], NULL, worker, NULL);

  long last = -1;
  int idle = 0, stuck = 0;
  for (;;) {                                 // 看门狗：1.5 秒没有推进就判定卡住
    usleep(5000);
    long now = atomic_load(&exits);
    if (now >= R * NT) break;
    if (now == last) { if (++idle >= 300) { stuck = 1; break; } } else idle = 0;
    last = now;
  }
  double w = wall() - w0;
  if (stuck) {
    printf("q7 %s n=%d stuck=yes exits=%ld/%ld\n", m, NT,
           atomic_load(&exits), R * NT);
    fflush(stdout);
    _exit(0);                                // 还有线程睡在屏障里，不可能 join
  }
  for (int i = 0; i < NT; i++) pthread_join(th[i], NULL);
  double t = cpu() - c0;
  printf("q7 %s n=%d stuck=no rounds=%ld wall=%.3f per=%.2fus cpu/round=%.2fus\n",
         m, NT, R, w, w / R * 1e6, t / R * 1e6);
  return 0;
}
