/* 第 6 步：把队列变成一个最小线程池。主线程提交任务，若干工作线程取走执行。
   用法：./q8 <工作线程数> [任务数] [每个任务的工作量，0 表示空任务] */
#include "sync.h"

enum { QCAP = 256 };                         /* 任务队列比第 0 步的队列深得多 */

typedef struct { int k; } Task;              /* 一个任务就是“做 k 份工作” */

static Task q[QCAP];
static int head, tail, count, closed;
static pthread_mutex_t lk = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t not_full = PTHREAD_COND_INITIALIZER;
static pthread_cond_t not_empty = PTHREAD_COND_INITIALIZER;
static long executed;
static Check wchk[32];

static void submit(Task t) {
  pthread_mutex_lock(&lk);
  while (count == QCAP) pthread_cond_wait(&not_full, &lk);
  q[tail] = t;
  tail = (tail + 1) % QCAP;
  count++;
  pthread_cond_signal(&not_empty);
  pthread_mutex_unlock(&lk);
}

static void *worker(void *a) {
  long id = (long)a;
  for (;;) {
    pthread_mutex_lock(&lk);
    while (count == 0 && !closed) pthread_cond_wait(&not_empty, &lk);
    if (count == 0) { pthread_mutex_unlock(&lk); return NULL; }   // 队列空且已关闭
    Task t = q[head];
    head = (head + 1) % QCAP;
    count--;
    executed++;
    pthread_cond_signal(&not_full);
    pthread_mutex_unlock(&lk);
    for (int i = 0; i < t.k; i++) work(&wchk[id]);                // 在锁外干活
  }
}

int main(int argc, char **argv) {
  int W = argc > 1 ? atoi(argv[1]) : 4;
  long M = argc > 2 ? atol(argv[2]) : 4000;
  int K = argc > 3 ? atoi(argv[3]) : 1;
  pthread_t th[32];
  double w0 = wall(), c0 = cpu();
  for (long i = 0; i < W; i++) pthread_create(&th[i], NULL, worker, (void *)i);
  double s0 = wall();
  for (long i = 0; i < M; i++) submit((Task){ K });
  double submit_t = wall() - s0;
  pthread_mutex_lock(&lk);
  closed = 1;
  pthread_cond_broadcast(&not_empty);        // 关闭时必须叫醒全部，否则有人永远等下去
  pthread_mutex_unlock(&lk);
  for (int i = 0; i < W; i++) pthread_join(th[i], NULL);
  double w = wall() - w0, t = cpu() - c0;
  double useful = 0;
  for (int i = 0; i < W; i++) useful += wchk[i].useful;
  printf("q8 w=%d m=%ld k=%d executed=%ld wall=%.3f cpu=%.3f useful=%.3f"
         " tasks/s=%.0f submit/s=%.0f\n",
         W, M, K, executed, w, t, useful, M / w, M / submit_t);
  return 0;
}
