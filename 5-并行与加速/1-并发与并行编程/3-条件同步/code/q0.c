/* 第 0 步：忙等版的有界队列。队列满了就放掉锁，立刻再查一次，什么也不做地空转。
   用法：./q0 [元素个数] */
#include "sync.h"

static Ring r;
static pthread_mutex_t lk = PTHREAD_MUTEX_INITIALIZER;
static long N = 4000;
static Check chk;

static void put(long v) {
  double t0 = 0;
  int waited = 0;
  for (;;) {
    pthread_mutex_lock(&lk);
    if (r.count < CAP) {                     // 条件成立，放进去就走
      push(&r, v);
      if (waited) {
        r.nwait_p++;
        r.blocked_p += wall() - t0;
        r.delay_p += wall() - r.t_notfull;   // 队列早就不满了，我们才刚看见
      }
      pthread_mutex_unlock(&lk);
      return;
    }
    pthread_mutex_unlock(&lk);               // 满了：放掉锁，马上再来看一眼
    if (!waited) { waited = 1; t0 = wall(); }
  }
}

static long get(void) {
  double t0 = 0;
  int waited = 0;
  for (;;) {
    pthread_mutex_lock(&lk);
    if (r.count > 0) {
      long v = pop(&r);
      if (waited) {
        r.nwait_c++;
        r.blocked_c += wall() - t0;
        r.delay_c += wall() - r.t_notempty;
      }
      pthread_mutex_unlock(&lk);
      return v;
    }
    pthread_mutex_unlock(&lk);
    if (!waited) { waited = 1; t0 = wall(); }
  }
}

static void *producer(void *a) {
  (void)a;
  for (long i = 1; i <= N; i++) put(i);
  return NULL;
}

static void *consumer(void *a) {
  (void)a;
  for (long i = 0; i < N; i++) { take(&chk, get()); work(&chk); }
  return NULL;
}

/* 各步共用的收尾：打印校验结果与这一轮的墙上时间、处理器时间和等待统计 */
static void report(const char *tag, double w, double t) {
  long nw = r.nwait_p + r.nwait_c;
  printf("%s n=%ld", tag, N);
  verdict(&chk, N);
  printf(" wall=%.3f cpu=%.3f useful=%.3f waste=%.3f waits=%ld delay=%.1fus\n",
         w, t, chk.useful, t - chk.useful, nw,
         nw ? (r.delay_p + r.delay_c) / nw * 1e6 : 0.0);
}

int main(int argc, char **argv) {
  if (argc > 1) N = atol(argv[1]);
  pthread_t p, c;
  double w0 = wall(), c0 = cpu();
  pthread_create(&p, NULL, producer, NULL);
  pthread_create(&c, NULL, consumer, NULL);
  pthread_join(p, NULL);
  pthread_join(c, NULL);
  report("q0", wall() - w0, cpu() - c0);
  return 0;
}
