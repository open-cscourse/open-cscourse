/* 第 1 步：细分任务。把 512 个单元切成 M 个小任务放进一个共享队列，线程取完一个再取下一个。
   量负载均衡改善了多少，并单独量出取一次任务的开销随争用怎么变。用法：./t1  */
#include "task.h"

static double r[NCELL];
static _Atomic long next_task;                 /* 共享队列退化成一个计数器 */
static int ntask;

typedef struct { int cpu; double busy; long got; } Hand;

static void *worker(void *a) {
  Hand *h = a;
  pin(h->cpu);
  double t0 = now();
  for (;;) {
    long k = atomic_fetch_add(&next_task, 1);  /* 领一个任务；取完就退出 */
    if (k >= ntask) break;
    h->got++;
    long lo = (long)NCELL * k / ntask, hi = (long)NCELL * (k + 1) / ntask;
    for (long i = lo; i < hi; i++) r[i] = cell(i);
  }
  h->busy = now() - t0;
  return NULL;
}

static double run(int n, int m, Hand *hand) {
  pthread_t th[8];
  ntask = m;
  atomic_store(&next_task, 0);
  for (int i = 0; i < n; i++) hand[i] = (Hand){ i, 0, 0 };
  double t0 = now();
  for (int i = 0; i < n; i++) pthread_create(&th[i], NULL, worker, &hand[i]);
  for (int i = 0; i < n; i++) pthread_join(th[i], NULL);
  return now() - t0;
}

/* 只取任务、不做任务：每条线程各做 POPS 次，量出一条线程取一次任务要等多久 */
#define POPS 1000000L
static _Atomic long pop_ctr;
static void *popper(void *a) {
  pin(*(int *)a);
  for (long k = 0; k < POPS; k++) atomic_fetch_add(&pop_ctr, 1);
  return NULL;
}

static double pop_cost(int n) {
  pthread_t th[8];
  int cpu[8];
  atomic_store(&pop_ctr, 0);
  double t0 = now();
  for (int i = 0; i < n; i++) { cpu[i] = i; pthread_create(&th[i], NULL, popper, &cpu[i]); }
  for (int i = 0; i < n; i++) pthread_join(th[i], NULL);
  return 1e9 * (now() - t0) / (double)POPS;
}

int main(void) {
  int ms[] = { 2, 4, 8, 32, 128, 512 }, nm = 6;
  int ps[] = { 2, 4 }, npp = 2;
  double base = 1e18, best[2][6], sum[2][6];
  Hand keep[2][6][8];
  for (int j = 0; j < npp; j++) for (int k = 0; k < nm; k++) best[j][k] = 1e18;
  for (int round = 0; round < ROUNDS; round++) {
    double t0 = now();
    for (long i = 0; i < NCELL; i++) r[i] = cell(i);
    double t = now() - t0;
    if (t < base) base = t;
    for (int j = 0; j < npp; j++)
      for (int k = 0; k < nm; k++) {
        Hand hand[8];
        t = run(ps[j], ms[k], hand);
        if (t < best[j][k]) {
          best[j][k] = t;
          sum[j][k] = treesum(r, 0, NCELL);
          memcpy(keep[j][k], hand, sizeof hand);
        }
      }
  }
  printf("base=%.4f\n", base);
  for (int j = 0; j < npp; j++)
    for (int k = 0; k < nm; k++) {
      int n = ps[j];
      double mx = 0, tot = 0;
      for (int i = 0; i < n; i++) { tot += keep[j][k][i].busy; mx = fmax(mx, keep[j][k][i].busy); }
      printf("p=%d m=%d t=%.4f speedup=%.2f same=%d imbal=%.2f grain=%.1f", n, ms[k],
             best[j][k], base / best[j][k], sum[j][k] == sum[0][0], mx * n / tot,
             1e6 * base / ms[k]);
      for (int i = 0; i < n; i++) printf(" got%d=%ld", i, keep[j][k][i].got);
      printf("\n");
    }
  for (int i = 0; i < 3; i++) {
    int n = (int[]){ 1, 2, 4 }[i];
    printf("pop p=%d ns=%.1f\n", n, pop_cost(n));
  }
  return 0;
}
