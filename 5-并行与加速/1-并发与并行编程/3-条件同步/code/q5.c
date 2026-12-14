/* 第 5 步之一：哲学家就餐。五个人围坐，每人要同时拿到左右两把叉子才能吃。
   用法：./q5 naive  [每人吃几顿] [两次取锁之间的微秒数]  人人先拿左手那把，循环等待
         ./q5 order  [每人吃几顿]  给叉子编号，总是先拿编号小的那把
         ./q5 limit  [每人吃几顿]  用一个计数信号量把同时上桌的人限制为四个 */
#include "sync.h"

enum { P = 5 };                              /* 哲学家与叉子的个数 */
static pthread_mutex_t forks[P];
static sem_t seats;
static pthread_mutex_t cnt_lk = PTHREAD_MUTEX_INITIALIZER;
static long served;                          /* 已经吃完的顿数，看进度用 */
static long M = 1000;
static int order, limit, gap;
static double acq[P];                        /* 每个人合计花在抢叉子上的时间 */
static Check chk[P];

static long progress(void) {
  pthread_mutex_lock(&cnt_lk);
  long v = served;
  pthread_mutex_unlock(&cnt_lk);
  return v;
}

static void *philosopher(void *a) {
  long id = (long)a;
  int first = (int)id, second = (int)((id + 1) % P);
  if (order && first > second) { int t = first; first = second; second = t; }
  for (long k = 0; k < M; k++) {
    double t0 = wall();
    if (limit) while (sem_wait(&seats) == -1 && errno == EINTR) continue;
    pthread_mutex_lock(&forks[first]);
    if (gap) usleep((useconds_t)gap);        // 把“人人都举着一把叉子”的窗口撑开
    pthread_mutex_lock(&forks[second]);
    acq[id] += wall() - t0;
    work(&chk[id]);                          // 吃饭
    pthread_mutex_unlock(&forks[second]);
    pthread_mutex_unlock(&forks[first]);
    if (limit) sem_post(&seats);
    pthread_mutex_lock(&cnt_lk);
    served++;
    pthread_mutex_unlock(&cnt_lk);
  }
  return NULL;
}

int main(int argc, char **argv) {
  const char *m = argc > 1 ? argv[1] : "order";
  if (argc > 2) M = atol(argv[2]);
  order = !strcmp(m, "order");
  limit = !strcmp(m, "limit");
  gap = !strcmp(m, "naive") ? 1000 : 0;      // 只有 naive 需要把窗口撑开，让死锁必然发生
  if (argc > 3) gap = atoi(argv[3]);
  for (int i = 0; i < P; i++) pthread_mutex_init(&forks[i], NULL);
  sem_init(&seats, 0, P - 1);                // 同时上桌的人数上限

  pthread_t th[P];
  double w0 = wall();
  for (long i = 0; i < P; i++) pthread_create(&th[i], NULL, philosopher, (void *)i);

  /* 看门狗：每 5 毫秒看一次进度，连续 1.5 秒一顿饭也没吃成就判定卡住，
     绝不让测试真的挂死 */
  long last = -1;
  int idle = 0, stuck = 0;
  for (;;) {
    usleep(5000);
    long now = progress();
    if (now >= (long)P * M) break;
    if (now == last) { if (++idle >= 300) { stuck = 1; break; } } else idle = 0;
    last = now;
  }
  double w = wall() - w0;
  if (stuck) {
    printf("q5 %s deadlock=yes served=%ld/%ld\n", m, progress(), (long)P * M);
    fflush(stdout);
    _exit(0);                                // 五条线程都举着叉子睡着，不可能 join
  }
  for (int i = 0; i < P; i++) pthread_join(th[i], NULL);
  double amax = 0, asum = 0, eat = 0;
  for (int i = 0; i < P; i++) {
    asum += acq[i];
    eat += chk[i].useful;
    if (acq[i] > amax) amax = acq[i];
  }
  printf("q5 %s deadlock=no served=%ld wall=%.3f meals/s=%.0f eat=%.3f"
         " par=%.2f acq=%.3f max=%.3f\n",
         m, progress(), w, P * M / w, eat, eat / w, asum / P, amax);
  return 0;
}
