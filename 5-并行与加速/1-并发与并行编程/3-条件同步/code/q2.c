/* 第 2 步：换成条件变量。等待的线程挂起，对方改完状态之后通知。
   用法：./q2 [元素个数]        跑同一个队列
         ./q2 lost             演示把检查与等待拆开之后丢掉的那次唤醒 */
#include "sync.h"

static Ring r;
static pthread_mutex_t lk = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t not_full = PTHREAD_COND_INITIALIZER;
static pthread_cond_t not_empty = PTHREAD_COND_INITIALIZER;
static long N = 4000;
static Check chk;

static void put(long v) {
  pthread_mutex_lock(&lk);
  while (r.count == CAP) {                   // 条件不成立就挂起，醒来重新检查
    double t0 = wall();
    r.nwait_p++;
    pthread_cond_wait(&not_full, &lk);       // 原子地放掉锁并睡下，醒来时锁已重新到手
    r.blocked_p += wall() - t0;
    r.delay_p += wall() - r.t_notfull;
  }
  push(&r, v);
  pthread_cond_signal(&not_empty);           // 队列不空了，叫一个等着取的人
  pthread_mutex_unlock(&lk);
}

static long get(void) {
  pthread_mutex_lock(&lk);
  while (r.count == 0) {
    double t0 = wall();
    r.nwait_c++;
    pthread_cond_wait(&not_empty, &lk);
    r.blocked_c += wall() - t0;
    r.delay_c += wall() - r.t_notempty;
  }
  long v = pop(&r);
  pthread_cond_signal(&not_full);            // 队列不满了，叫一个等着放的人
  pthread_mutex_unlock(&lk);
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

/* ---- lost 模式：一次性的握手，用来看清“检查”与“等待”之间那道缝 ---- */

static int ready;                            /* 同步条件就是它变成 1 */
static int woke;                             /* 等待方是否真的走出了等待 */

static void *waiter_broken(void *a) {
  (void)a;
  pthread_mutex_lock(&lk);
  int go = ready;                            // 在锁里检查条件
  pthread_mutex_unlock(&lk);                 // 放掉锁：从这里到下一行是一道缝
  usleep(20000);                             // 把缝撑开，让通知必定落在里面
  if (!go) {
    pthread_mutex_lock(&lk);
    pthread_cond_wait(&not_empty, &lk);      // 等的是下一次通知，刚才那次已经没了
    pthread_mutex_unlock(&lk);
  }
  pthread_mutex_lock(&lk);
  woke = 1;
  pthread_cond_signal(&not_full);
  pthread_mutex_unlock(&lk);
  return NULL;
}

static void *waiter_ok(void *a) {
  (void)a;
  pthread_mutex_lock(&lk);
  while (!ready)                             // 检查与等待之间一直握着锁
    pthread_cond_wait(&not_empty, &lk);
  woke = 1;
  pthread_cond_signal(&not_full);
  pthread_mutex_unlock(&lk);
  return NULL;
}

/* 等待方在 ms 毫秒内有没有走出等待。超时就报告它卡住了，不让测试真的挂死。
   超时取得很宽松，这台机器负载重的时候正确的那一支也可能慢上一两秒。 */
static int run_handshake(void *(*waiter)(void *), int ms) {
  pthread_t w;
  pthread_create(&w, NULL, waiter, NULL);
  usleep(10000);                             // 让等待方先走到检查条件那一步
  pthread_mutex_lock(&lk);
  ready = 1;
  pthread_cond_signal(&not_empty);           // 改完状态再通知
  pthread_mutex_unlock(&lk);

  struct timespec ts;
  clock_gettime(CLOCK_REALTIME, &ts);
  ts.tv_sec += ms / 1000;
  ts.tv_nsec += (long)(ms % 1000) * 1000000L;
  if (ts.tv_nsec >= 1000000000L) { ts.tv_sec++; ts.tv_nsec -= 1000000000L; }
  pthread_mutex_lock(&lk);
  while (!woke)
    if (pthread_cond_timedwait(&not_full, &lk, &ts) == ETIMEDOUT) break;
  int ok = woke;
  pthread_mutex_unlock(&lk);
  return ok;
}

int main(int argc, char **argv) {
  if (argc > 1 && !strncmp(argv[1], "lost", 4)) {
    int broken = !strcmp(argv[1], "lost");
    int ok = run_handshake(broken ? waiter_broken : waiter_ok, 3000);
    printf("q2 %s=%s\n", broken ? "broken" : "correct", ok ? "woke" : "stuck");
    fflush(stdout);
    _exit(0);                                // 卡住的那条线程还在等，直接结束进程
  }
  if (argc > 1) N = atol(argv[1]);
  pthread_t p, c;
  double w0 = wall(), c0 = cpu();
  pthread_create(&p, NULL, producer, NULL);
  pthread_create(&c, NULL, consumer, NULL);
  pthread_join(p, NULL);
  pthread_join(c, NULL);
  double w = wall() - w0, t = cpu() - c0;
  long nw = r.nwait_p + r.nwait_c;
  printf("q2 n=%ld", N);
  verdict(&chk, N);
  printf(" wall=%.3f cpu=%.3f useful=%.3f waste=%.3f waits=%ld delay=%.1fus\n",
         w, t, chk.useful, t - chk.useful, nw,
         nw ? (r.delay_p + r.delay_c) / nw * 1e6 : 0.0);
  return 0;
}
