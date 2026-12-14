/* 第 5 步之二：读者写者。读可以共享，写必须独占，三种策略各自饿死谁。
   用法：./q6 <rp|wp|fair> [读者数] [写者数] [毫秒数]
   rp 读优先，wp 写优先，fair 按到达次序排队 */
#include "sync.h"
#include <stdatomic.h>

static pthread_mutex_t lk = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t c_turn = PTHREAD_COND_INITIALIZER;   /* 等轮到自己排队 */
static pthread_cond_t c_ok = PTHREAD_COND_INITIALIZER;     /* 等资源腾出来 */
static pthread_cond_t c_read = PTHREAD_COND_INITIALIZER;   /* rp、wp 用的读者队列 */

static int nreader, nwriter, waiting_w;
static long next_tick, serving;              /* fair 版的取号机与叫号器 */
static enum { RP, WP, FAIR } policy;
static atomic_int stop;
static int NR = 6, NW = 2, MS = 300;
static long reads, writes;
static double rmax, wmax;

static void rd_lock(void) {
  pthread_mutex_lock(&lk);
  if (policy == FAIR) {
    long my = next_tick++;
    while (my != serving) pthread_cond_wait(&c_turn, &lk);
    while (nwriter) pthread_cond_wait(&c_ok, &lk);
    nreader++;
    serving++;                               // 让排在后面的人也进来，读者因此能共享
    pthread_cond_broadcast(&c_turn);
  } else {
    /* rp 只等正在写的人；wp 还要给已经在排队的写者让路 */
    while (nwriter || (policy == WP && waiting_w)) pthread_cond_wait(&c_read, &lk);
    nreader++;
  }
  pthread_mutex_unlock(&lk);
}

static void rd_unlock(void) {
  pthread_mutex_lock(&lk);
  if (--nreader == 0) pthread_cond_broadcast(&c_ok);   // 最后一个读者离开，写者才有机会
  pthread_mutex_unlock(&lk);
}

static void wr_lock(void) {
  pthread_mutex_lock(&lk);
  if (policy == FAIR) {
    long my = next_tick++;
    while (my != serving) pthread_cond_wait(&c_turn, &lk);
    while (nwriter || nreader) pthread_cond_wait(&c_ok, &lk);
    nwriter = 1;                             // serving 不动，写完才交棒
  } else {
    waiting_w++;
    while (nwriter || nreader) pthread_cond_wait(&c_ok, &lk);
    waiting_w--;
    nwriter = 1;
  }
  pthread_mutex_unlock(&lk);
}

static void wr_unlock(void) {
  pthread_mutex_lock(&lk);
  nwriter = 0;
  if (policy == FAIR) {
    serving++;
    pthread_cond_broadcast(&c_turn);
    pthread_cond_broadcast(&c_ok);
  } else if (policy == WP && waiting_w) {
    pthread_cond_broadcast(&c_ok);           // 还有写者排队，先轮不到读者
  } else {
    pthread_cond_broadcast(&c_read);
    pthread_cond_broadcast(&c_ok);
  }
  pthread_mutex_unlock(&lk);
}

static Check rchk[16], wchk[16];

static void *reader(void *a) {
  long id = (long)a;
  double worst = 0;
  long n = 0;
  while (!atomic_load(&stop)) {
    double t0 = wall();
    rd_lock();
    double d = wall() - t0;
    if (d > worst) worst = d;
    work(&rchk[id]);                         // 读
    rd_unlock();
    n++;
  }
  pthread_mutex_lock(&lk);
  reads += n;
  if (worst > rmax) rmax = worst;
  pthread_mutex_unlock(&lk);
  return NULL;
}

static void *writer(void *a) {
  long id = (long)a;
  double worst = 0;
  long n = 0;
  while (!atomic_load(&stop)) {
    double t0 = wall();
    wr_lock();
    double d = wall() - t0;
    if (d > worst) worst = d;
    work(&wchk[id]);                         // 写
    wr_unlock();
    n++;
  }
  pthread_mutex_lock(&lk);
  writes += n;
  if (worst > wmax) wmax = worst;
  pthread_mutex_unlock(&lk);
  return NULL;
}

int main(int argc, char **argv) {
  const char *m = argc > 1 ? argv[1] : "fair";
  policy = !strcmp(m, "rp") ? RP : !strcmp(m, "wp") ? WP : FAIR;
  if (argc > 2) NR = atoi(argv[2]);
  if (argc > 3) NW = atoi(argv[3]);
  if (argc > 4) MS = atoi(argv[4]);

  pthread_t rt[16], wt[16];
  double w0 = wall();
  for (long i = 0; i < NR; i++) pthread_create(&rt[i], NULL, reader, (void *)i);
  for (long i = 0; i < NW; i++) pthread_create(&wt[i], NULL, writer, (void *)i);
  usleep((useconds_t)MS * 1000);
  atomic_store(&stop, 1);
  pthread_mutex_lock(&lk);                   // 收工时把所有等待者都叫一遍，免得有人留在队列里
  pthread_cond_broadcast(&c_turn);
  pthread_cond_broadcast(&c_ok);
  pthread_cond_broadcast(&c_read);
  pthread_mutex_unlock(&lk);
  for (int i = 0; i < NR; i++) pthread_join(rt[i], NULL);
  for (int i = 0; i < NW; i++) pthread_join(wt[i], NULL);
  double w = wall() - w0;
  printf("q6 %s r=%d w=%d wall=%.3f reads=%ld writes=%ld rwait=%.3f wwait=%.3f\n",
         m, NR, NW, w, reads, writes, rmax, wmax);
  return 0;
}
