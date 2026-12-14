/* 第 1 步：把空转换成睡一小会儿再查一次。睡多久由命令行给出。
   用法：./q1 <睡眠微秒数> [元素个数]，睡眠微秒数为 0 时退回第 0 步的忙等 */
#include "sync.h"

static Ring r;
static pthread_mutex_t lk = PTHREAD_MUTEX_INITIALIZER;
static long N = 4000;
static long US = 100;                        /* 两次检查之间睡多久 */
static Check chk;

static void put(long v) {
  double t0 = 0;
  int waited = 0;
  for (;;) {
    pthread_mutex_lock(&lk);
    if (r.count < CAP) {
      push(&r, v);
      if (waited) {
        r.nwait_p++;
        r.blocked_p += wall() - t0;
        r.delay_p += wall() - r.t_notfull;
      }
      pthread_mutex_unlock(&lk);
      return;
    }
    pthread_mutex_unlock(&lk);
    if (!waited) { waited = 1; t0 = wall(); }
    if (US) usleep((useconds_t)US);          // 睡一小会儿，醒来再查一次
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
    if (US) usleep((useconds_t)US);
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

int main(int argc, char **argv) {
  if (argc > 1) US = atol(argv[1]);
  if (argc > 2) N = atol(argv[2]);
  pthread_t p, c;
  double w0 = wall(), c0 = cpu();
  pthread_create(&p, NULL, producer, NULL);
  pthread_create(&c, NULL, consumer, NULL);
  pthread_join(p, NULL);
  pthread_join(c, NULL);
  double w = wall() - w0, t = cpu() - c0;
  long nw = r.nwait_p + r.nwait_c;
  printf("q1 us=%ld n=%ld", US, N);
  verdict(&chk, N);
  printf(" wall=%.3f cpu=%.3f useful=%.3f waste=%.3f waits=%ld delay=%.1fus\n",
         w, t, chk.useful, t - chk.useful, nw,
         nw ? (r.delay_p + r.delay_c) / nw * 1e6 : 0.0);
  return 0;
}
