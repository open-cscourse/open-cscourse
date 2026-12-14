/* 第 4 步：用两个计数信号量重写同一个队列。empty 数空槽，fill 数已放进去的元素，
   队列本身的读写仍然要一把互斥量。用法：./q4 [元素个数] */
#include "sync.h"

static Ring r;
static pthread_mutex_t lk = PTHREAD_MUTEX_INITIALIZER;
static sem_t empty, fill;
static long N = 4000;
static Check chk;

/* 先试一下，拿不到才算一次真正的等待，顺便记下被挡住多久 */
static void wait_on(sem_t *s, long *n, double *blocked) {
  if (sem_trywait(s) == 0) return;
  double t0 = wall();
  (*n)++;
  while (sem_wait(s) == -1 && errno == EINTR) continue;
  *blocked += wall() - t0;
}

static void put(long v) {
  wait_on(&empty, &r.nwait_p, &r.blocked_p);   // 取走一个空槽
  pthread_mutex_lock(&lk);
  push(&r, v);
  pthread_mutex_unlock(&lk);
  sem_post(&fill);                             // 多出一个可取的元素
}

static long get(void) {
  wait_on(&fill, &r.nwait_c, &r.blocked_c);
  pthread_mutex_lock(&lk);
  long v = pop(&r);
  pthread_mutex_unlock(&lk);
  sem_post(&empty);
  return v;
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
  if (argc > 1) N = atol(argv[1]);
  sem_init(&empty, 0, CAP);                    // 一开始有 CAP 个空槽
  sem_init(&fill, 0, 0);                       // 一个元素也没有
  pthread_t p, c;
  double w0 = wall(), c0 = cpu();
  pthread_create(&p, NULL, producer, NULL);
  pthread_create(&c, NULL, consumer, NULL);
  pthread_join(p, NULL);
  pthread_join(c, NULL);
  double w = wall() - w0, t = cpu() - c0;
  int ve = -1, vf = -1;
  sem_getvalue(&empty, &ve);
  sem_getvalue(&fill, &vf);
  printf("q4 n=%ld", N);
  verdict(&chk, N);
  printf(" wall=%.3f cpu=%.3f useful=%.3f waste=%.3f waits=%ld empty+fill=%d\n",
         w, t, chk.useful, t - chk.useful, r.nwait_p + r.nwait_c, ve + vf);
  return 0;
}
