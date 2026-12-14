/* 第 2 步：把线程数从 1 扫到 8，每个配置多轮取最快的一轮，输出加速比与效率。
   pin 模式把第 i 条线程绑在第 i 号逻辑处理器上（本机 0 号与 1 号在两个物理核上，
   2 号与 3 号是它们的同胞），free 模式交给内核放。
   用法：./p2 pin|free [最大线程数]  */
#include "par.h"

typedef struct { long lo, hi, out; int cpu; } Job;

static void *part(void *a) {
  Job *j = a;
  if (j->cpu >= 0) pin(j->cpu);
  j->out = hits(j->lo, j->hi);
  return NULL;
}

static double run(int n, int bind, long *sum) {
  pthread_t th[64];
  Job job[64];
  *sum = 0;
  for (int i = 0; i < n; i++)
    job[i] = (Job){ NBASE * i / n, NBASE * (i + 1) / n, 0, bind ? i % 4 : -1 };
  double t0 = now();
  for (int i = 0; i < n; i++) pthread_create(&th[i], NULL, part, &job[i]);
  for (int i = 0; i < n; i++) pthread_join(th[i], NULL);
  double t = now() - t0;
  for (int i = 0; i < n; i++) *sum += job[i].out;
  return t;
}

int main(int argc, char **argv) {
  int bind = argc > 1 && !strcmp(argv[1], "pin");
  int pmax = argc > 2 ? atoi(argv[2]) : 8;
  double best[65], t1 = 0;
  long sum = 0;
  for (int p = 1; p <= pmax; p++) best[p] = 1e18;
  for (int r = 0; r < ROUNDS; r++)
    for (int p = 1; p <= pmax; p++) {          /* 各个线程数交错着测，不是一个测完再测下一个 */
      double t = run(p, bind, &sum);
      if (t < best[p]) best[p] = t;
    }
  t1 = best[1];
  printf("mode=%s hits=%ld\n", bind ? "pin" : "free", sum);
  for (int p = 1; p <= pmax; p++)
    printf("p=%d t=%.4f speedup=%.2f eff=%.2f gain=%.2f\n", p, best[p], t1 / best[p],
           t1 / best[p] / p, p > 1 ? best[p - 1] / best[p] : 1.0);
  return 0;
}
