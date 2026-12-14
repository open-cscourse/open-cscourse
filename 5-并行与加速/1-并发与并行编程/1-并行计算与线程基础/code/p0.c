/* 第 0 步：把问题立住。先测串行基准，再说明“同时存在两条执行流”与“两条执行流真的同时
   推进”不是一回事：把两条线程绑在同一个逻辑处理器上，墙上时间与串行一样长，处理器时间
   也一样；绑在两个物理核上，墙上时间减半而处理器时间翻倍。
   三种情形交错着测，机器上别的负载对它们影响相同。
   用法：./p0 [样本数]  */
#include "par.h"

static long nsamp = NBASE;

typedef struct { long lo, hi, out; int cpu; } Job;

static void *worker(void *a) {
  Job *j = a;
  pin(j->cpu);
  j->out = hits(j->lo, j->hi);
  return NULL;
}

/* 把样本区间切成两段交给两条线程，分别绑在 cpu[0] 和 cpu[1] 上 */
static double two(const int *cpu, long *sum) {
  pthread_t th[2];
  Job job[2] = { { 0, nsamp / 2, 0, cpu[0] }, { nsamp / 2, nsamp, 0, cpu[1] } };
  double t0 = now();
  pthread_create(&th[0], NULL, worker, &job[0]);
  pthread_create(&th[1], NULL, worker, &job[1]);
  pthread_join(th[0], NULL);
  pthread_join(th[1], NULL);
  double t = now() - t0;
  *sum = job[0].out + job[1].out;
  return t;
}

int main(int argc, char **argv) {
  if (argc > 1) nsamp = atol(argv[1]);
  int same_cpu[2] = { 0, 0 }, two_cores[2] = { 0, 1 };
  double bw[3] = { 1e18, 1e18, 1e18 }, bc[3] = { 0, 0, 0 };
  long sum[3] = { 0, 0, 0 };
  for (int r = 0; r < ROUNDS; r++) {
    double c0 = cpu_now(), t0 = now();
    sum[0] = hits(0, nsamp);                   /* 串行：主线程自己算 */
    double t = now() - t0, c = cpu_now() - c0;
    if (t < bw[0]) bw[0] = t, bc[0] = c;
    c0 = cpu_now();
    t = two(same_cpu, &sum[1]);                /* 两条线程挤在 0 号逻辑处理器上 */
    c = cpu_now() - c0;
    if (t < bw[1]) bw[1] = t, bc[1] = c;
    c0 = cpu_now();
    t = two(two_cores, &sum[2]);               /* 两条线程分在两个物理核上 */
    c = cpu_now() - c0;
    if (t < bw[2]) bw[2] = t, bc[2] = c;
  }
  printf("n=%ld hits=%ld same=%d pi=%.6f\n", nsamp, sum[0],
         sum[0] == sum[1] && sum[1] == sum[2], 4.0 * (double)sum[0] / (double)nsamp);
  const char *name[3] = { "base", "one", "two" };
  for (int i = 0; i < 3; i++)
    printf("mode=%s wall=%.4f cpu=%.4f s=%.2f cpu_ratio=%.2f\n", name[i], bw[i], bc[i],
           bw[0] / bw[i], bc[i] / bc[0]);
  return 0;
}
