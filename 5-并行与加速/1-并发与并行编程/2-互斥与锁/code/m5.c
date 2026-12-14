/* 第 5 步：自适应自旋，以及几种用错锁的后果。
   ./m5 mix <spin|mutex|adaptive> <线程数> <毫秒数>   临界区长短混合时三种等待方式的吞吐
   ./m5 bug forget      持锁者不解锁，别人还能不能拿到
   ./m5 bug again       同一条线程对同一把锁加两次，三种锁类型各是什么结果
   ./m5 bug abba        两条线程按相反次序取两把锁，在子进程里跑，带超时 */
#include "bench.h"
#include <errno.h>
#include <signal.h>
#include <sys/wait.h>

static _Alignas(LINE) atomic_int bit;
static pthread_mutex_t mu;
static int use_spin;
static int nth = 4, ms = 300;
static atomic_int stop;
static long got[MAXT], guarded;
static pthread_barrier_t gate;

static void lock_it(void) {
  if (!use_spin) { pthread_mutex_lock(&mu); return; }
  for (;;) {
    while (atomic_load_explicit(&bit, memory_order_relaxed)) __builtin_ia32_pause();
    if (!atomic_exchange_explicit(&bit, 1, memory_order_acquire)) return;
  }
}
static void unlock_it(void) {
  if (use_spin) atomic_store_explicit(&bit, 0, memory_order_release);
  else pthread_mutex_unlock(&mu);
}

/* 混合负载：九成的临界区只有零点几微秒，一成要二十微秒。 */
static void *mixer(void *a) {
  long id = (long)a;
  unsigned seed = 12345u + (unsigned)id;
  pin((int)id);
  pthread_barrier_wait(&gate);
  while (!atomic_load_explicit(&stop, memory_order_relaxed)) {
    seed = seed * 1103515245u + 12345u;
    double len = (seed >> 16) % 10 == 0 ? 20.0 : 0.2;
    lock_it();
    guarded++;
    burn_us(len);
    unlock_it();
    got[id]++;
  }
  return NULL;
}

static long deadline_lock(pthread_mutex_t *m, long wait_ms) {
  struct timespec ts;
  clock_gettime(CLOCK_REALTIME, &ts);
  ts.tv_nsec += (wait_ms % 1000) * 1000000L;
  ts.tv_sec += wait_ms / 1000 + ts.tv_nsec / 1000000000L;
  ts.tv_nsec %= 1000000000L;
  return pthread_mutex_timedlock(m, &ts);
}

static void *forgetter(void *a) {
  (void)a;
  pthread_mutex_lock(&mu);                     /* 拿了就走，忘了解锁 */
  return NULL;
}

static pthread_mutex_t la, lb;
static atomic_int reached;

static void *ab(void *a) {
  (void)a;
  pthread_mutex_lock(&la);
  nap_us(20000);
  atomic_fetch_add(&reached, 1);
  pthread_mutex_lock(&lb);                     /* 先 A 后 B */
  pthread_mutex_unlock(&lb);
  pthread_mutex_unlock(&la);
  return NULL;
}
static void *ba(void *a) {
  (void)a;
  pthread_mutex_lock(&lb);
  nap_us(20000);
  atomic_fetch_add(&reached, 1);
  pthread_mutex_lock(&la);                     /* 先 B 后 A，次序正好相反 */
  pthread_mutex_unlock(&la);
  pthread_mutex_unlock(&lb);
  return NULL;
}

static int bugs(const char *which) {
  if (!strcmp(which, "forget")) {
    pthread_mutex_init(&mu, NULL);
    pthread_t t;
    pthread_create(&t, NULL, forgetter, NULL);
    pthread_join(t, NULL);
    int rc = (int)deadline_lock(&mu, 200);
    printf("forget rc=%d timedout=%d\n", rc, rc == ETIMEDOUT);
    return 0;
  }
  if (!strcmp(which, "again")) {
    int types[3] = { PTHREAD_MUTEX_DEFAULT, PTHREAD_MUTEX_ERRORCHECK, PTHREAD_MUTEX_RECURSIVE };
    const char *tn[3] = { "default", "errorcheck", "recursive" };
    int rc[3];
    for (int i = 0; i < 3; i++) {
      pthread_mutexattr_t at;
      pthread_mutexattr_init(&at);
      pthread_mutexattr_settype(&at, types[i]);
      pthread_mutex_init(&mu, &at);
      pthread_mutex_lock(&mu);
      rc[i] = (int)deadline_lock(&mu, 200);    /* 第二次加锁，最多等 200 毫秒 */
      if (rc[i] == 0) pthread_mutex_unlock(&mu);
      pthread_mutex_unlock(&mu);
      pthread_mutex_destroy(&mu);
    }
    printf("again %s=%d %s=%d %s=%d EDEADLK=%d ETIMEDOUT=%d\n",
           tn[0], rc[0], tn[1], rc[1], tn[2], rc[2], EDEADLK, ETIMEDOUT);
    return 0;
  }
  /* abba：真的会卡死，所以放到子进程里，并且把“确实卡住”当作预期结果 */
  pid_t p = fork();
  if (p == 0) {
    pthread_mutex_init(&la, NULL);
    pthread_mutex_init(&lb, NULL);
    pthread_t x, y;
    pthread_create(&x, NULL, ab, NULL);
    pthread_create(&y, NULL, ba, NULL);
    pthread_join(x, NULL);
    pthread_join(y, NULL);
    _exit(0);
  }
  for (int i = 0; i < 100; i++) {              /* 最多等一秒 */
    int st;
    if (waitpid(p, &st, WNOHANG) == p) { printf("abba stuck=0\n"); return 1; }
    nap_us(10000);
  }
  kill(p, SIGKILL);
  waitpid(p, NULL, 0);
  printf("abba stuck=1\n");
  return 0;
}

int main(int argc, char **argv) {
  const char *what = argc > 1 ? argv[1] : "mix";
  if (!strcmp(what, "bug")) return bugs(argc > 2 ? argv[2] : "abba");
  const char *how = argc > 2 ? argv[2] : "mutex";
  if (argc > 3) nth = atoi(argv[3]);
  if (argc > 4) ms = atoi(argv[4]);
  use_spin = !strcmp(how, "spin");
  pthread_mutexattr_t at;
  pthread_mutexattr_init(&at);
  if (!strcmp(how, "adaptive"))                /* 先自旋一小会儿，不成再进内核睡 */
    pthread_mutexattr_settype(&at, PTHREAD_MUTEX_ADAPTIVE_NP);
  pthread_mutex_init(&mu, &at);
  pthread_t t[MAXT];
  pthread_barrier_init(&gate, NULL, nth + 1);
  for (long i = 0; i < nth; i++) pthread_create(&t[i], NULL, mixer, (void *)i);
  pthread_barrier_wait(&gate);
  double w0 = wall_us();
  nap_us((long)ms * 1000);
  atomic_store(&stop, 1);
  for (int i = 0; i < nth; i++) pthread_join(t[i], NULL);
  double w1 = wall_us();
  long ops = 0, lo = got[0], hi = got[0];
  for (int i = 0; i < nth; i++) { ops += got[i]; if (got[i] < lo) lo = got[i]; if (got[i] > hi) hi = got[i]; }
  printf("mix %s nth=%d ops=%ld sum=%ld Kops=%.2f min/max=%.2f\n",
         how, nth, ops, guarded, (double)ops / (w1 - w0) * 1000.0, (double)lo / (double)hi);
  return 0;
}
