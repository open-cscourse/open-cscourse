/* 第 1 步：切成两半。串行的一轮与两条线程的一轮交错着测，机器上别的负载对它们影响相同。
   放置方式分三种：交给内核、绑在两个物理核上、绑在同一个物理核的一对同胞上。
   用法：./p1 free|core|smt [样本数]  */
#include "par.h"

static long nsamp = NBASE;

typedef struct { long lo, hi, out; int cpu; } Job;

static void *half(void *a) {
  Job *j = a;
  if (j->cpu >= 0) pin(j->cpu);
  j->out = hits(j->lo, j->hi);                 /* 各算一半的样本 */
  return NULL;
}

static double two_threads(const int *cpus, long *sum) {
  pthread_t th[2];
  Job job[2] = { { 0, nsamp / 2, 0, cpus[0] }, { nsamp / 2, nsamp, 0, cpus[1] } };
  double t0 = now();
  pthread_create(&th[0], NULL, half, &job[0]);
  pthread_create(&th[1], NULL, half, &job[1]);
  pthread_join(th[0], NULL);                   /* 汇合：两条都回来了，部分和才齐 */
  pthread_join(th[1], NULL);
  double t = now() - t0;
  *sum = job[0].out + job[1].out;
  return t;
}

int main(int argc, char **argv) {
  const char *mode = argc > 1 ? argv[1] : "free";
  if (argc > 2) nsamp = atol(argv[2]);
  int free_[2] = { -1, -1 }, core[2] = { 0, 1 }, smt[2] = { 0, 2 };
  const int *cpus = !strcmp(mode, "core") ? core : !strcmp(mode, "smt") ? smt : free_;
  double b1 = 1e18, b2 = 1e18;
  long s1 = 0, s2 = 0;
  long extra = NBASE / (nsamp * 4 + 1);        /* 规模越小一轮越便宜，就多测几轮压住噪声 */
  int rounds = ROUNDS + (int)(extra > 4000 ? 4000 : extra);
  for (int r = 0; r < rounds; r++) {
    double t0 = now();
    s1 = hits(0, nsamp);
    double t = now() - t0;
    if (t < b1) b1 = t;
    t = two_threads(cpus, &s2);
    if (t < b2) b2 = t;
  }
  printf("mode=%s n=%ld hits=%ld same=%d t1=%.6f t2=%.6f speedup=%.2f eff=%.2f\n",
         mode, nsamp, s1, s1 == s2, b1, b2, b1 / b2, b1 / b2 / 2);
  return 0;
}
