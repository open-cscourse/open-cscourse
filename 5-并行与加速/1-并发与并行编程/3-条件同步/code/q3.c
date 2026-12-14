/* 第 3 步：为什么等待必须写在 while 里，以及通知一个与通知全部的差别。
   用法：./q3 if      一个生产者、三个消费者，等待只检查一次条件
         ./q3 while   同上，但把等待包在 while 里
         ./q3 one     八个消费者共用一个条件变量，改完状态就 broadcast
         ./q3 two     八个消费者等在自己那个条件变量上，改完状态只 signal */
#include "sync.h"

static Ring r;
static pthread_mutex_t lk = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t cv = PTHREAD_COND_INITIALIZER;        /* 生产者消费者共用的那一个 */
static pthread_cond_t not_full = PTHREAD_COND_INITIALIZER;
static pthread_cond_t not_empty = PTHREAD_COND_INITIALIZER;

static long N = 2000;
static int K = 3;                            /* 消费者个数 */
static int use_while = 1, one_cv, bcast = 1, done;
static long underflow, requeue, wakeups;
static Check chk, pchk;

static pthread_cond_t *cv_full(void) { return one_cv ? &cv : &not_full; }
static pthread_cond_t *cv_empty(void) { return one_cv ? &cv : &not_empty; }

static void notify_empty(void) {             // 告诉大家队列不空了
  if (bcast) pthread_cond_broadcast(cv_empty()); else pthread_cond_signal(cv_empty());
}

static void *producer(void *a) {
  (void)a;
  for (long i = 1; i <= N; i++) {
    work(&pchk);                             // 慢慢生产，让消费者都睡下去
    pthread_mutex_lock(&lk);
    while (r.count == CAP) pthread_cond_wait(cv_full(), &lk);
    push(&r, i);
    notify_empty();
    pthread_mutex_unlock(&lk);
  }
  pthread_mutex_lock(&lk);
  done = 1;
  pthread_cond_broadcast(cv_empty());        // 收工时必须叫醒全部，否则有人永远睡着
  pthread_mutex_unlock(&lk);
  return NULL;
}

static void *consumer(void *a) {
  (void)a;
  for (;;) {
    pthread_mutex_lock(&lk);
    if (use_while) {
      while (r.count == 0 && !done) {        // 对：醒来重新检查，条件不成立就接着睡
        pthread_cond_wait(cv_empty(), &lk);
        wakeups++;
        if (r.count == 0 && !done) requeue++;
      }
    } else if (r.count == 0 && !done) {      // 错：只检查一次，醒来就当条件已经成立
      pthread_cond_wait(cv_empty(), &lk);
      wakeups++;
    }
    if (r.count == 0) {
      if (!done) underflow++;                // 一起被叫醒的人里，除第一个外都扑了个空
      pthread_mutex_unlock(&lk);
      if (done) return NULL;
      continue;
    }
    take(&chk, pop(&r));
    if (bcast) pthread_cond_broadcast(cv_full()); else pthread_cond_signal(cv_full());
    pthread_mutex_unlock(&lk);
  }
}

int main(int argc, char **argv) {
  const char *m = argc > 1 ? argv[1] : "while";
  if (argc > 2) N = atol(argv[2]);
  if (!strcmp(m, "if")) use_while = 0;
  if (!strcmp(m, "one")) { one_cv = 1; K = 8; }
  if (!strcmp(m, "two")) { bcast = 0; K = 8; }

  pthread_t p, c[16];
  double w0 = wall(), c0 = cpu();
  pthread_create(&p, NULL, producer, NULL);
  for (int i = 0; i < K; i++) pthread_create(&c[i], NULL, consumer, NULL);
  pthread_join(p, NULL);
  for (int i = 0; i < K; i++) pthread_join(c[i], NULL);
  printf("q3 %s n=%ld k=%d got=%ld underflow=%ld wakeups=%ld requeue=%ld"
         " ratio=%.2f wall=%.3f cpu=%.3f\n",
         m, N, K, chk.cnt, underflow, wakeups, requeue,
         wakeups ? (double)requeue / wakeups : 0.0, wall() - w0, cpu() - c0);
  return 0;
}
