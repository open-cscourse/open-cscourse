/* 第 0 步：静态划分。把 512 个单元平均切成 P 份交给 P 条线程，
   量各条线程的忙闲差距与总加速比。用法：./t0  */
#include "task.h"

static double r[NCELL];

typedef struct { long lo, hi; int cpu; double busy; long evals; } Part;

static void *worker(void *a) {
  Part *p = a;
  pin(p->cpu);
  tl_evals = 0;
  double t0 = now();
  for (long i = p->lo; i < p->hi; i++) r[i] = cell(i);   /* 自己那一段，一口气做完 */
  p->busy = now() - t0;
  p->evals = tl_evals;
  return NULL;
}

static double run(int n, Part *job) {
  pthread_t th[8];
  for (int i = 0; i < n; i++)
    job[i] = (Part){ (long)NCELL * i / n, (long)NCELL * (i + 1) / n, i, 0, 0 };
  double t0 = now();
  for (int i = 0; i < n; i++) pthread_create(&th[i], NULL, worker, &job[i]);
  for (int i = 0; i < n; i++) pthread_join(th[i], NULL);
  return now() - t0;
}

int main(void) {
  int plist[] = { 1, 2, 4 }, np = 3;
  double best[3] = { 1e18, 1e18, 1e18 }, sum[3] = { 0, 0, 0 };
  Part keep[3][8];
  for (int round = 0; round < ROUNDS; round++)
    for (int j = 0; j < np; j++) {                       /* 几个线程数交错着测 */
      Part job[8];
      double t;
      if (plist[j] == 1) {                               /* 串行基准，一条线程也不创建 */
        tl_evals = 0;
        double t0 = now();
        for (long i = 0; i < NCELL; i++) r[i] = cell(i);
        t = now() - t0;
        job[0] = (Part){ 0, NCELL, 0, t, tl_evals };
      } else {
        t = run(plist[j], job);
      }
      if (t < best[j]) {
        best[j] = t;
        sum[j] = treesum(r, 0, NCELL);
        memcpy(keep[j], job, sizeof job);
      }
    }
  printf("sum=%.12f cells=%d\n", sum[0], NCELL);
  for (int j = 0; j < np; j++) {
    int n = plist[j];
    double mx = 0, tot = 0;
    for (int i = 0; i < n; i++) { tot += keep[j][i].busy; mx = fmax(mx, keep[j][i].busy); }
    printf("p=%d t=%.4f speedup=%.2f same=%d imbal=%.2f idle=%.2f", n, best[j],
           best[0] / best[j], sum[j] == sum[0], mx * n / tot, 1.0 - tot / (mx * n));
    for (int i = 0; i < n; i++) printf(" busy%d=%.4f", i, keep[j][i].busy);
    for (int i = 0; i < n; i++) printf(" ev%d=%ld", i, keep[j][i].evals);
    printf("\n");
  }
  return 0;
}
