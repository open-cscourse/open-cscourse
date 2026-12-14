/* 第 3 步：在同一个程序里加一段比例可调的串行工作。串行段与并行段用的是同一个核函数，
   所以“串行工作占的比例”就等于分给串行段的样本比例，不必另行标定。
   strong 模式固定总规模，weak 模式让并行段的规模随线程数一起放大。
   用法：./p3 strong [线程数] | ./p3 weak [串行比例的百分数]  */
#include "par.h"

typedef struct { long lo, hi, out; int cpu; } Job;

static void *part(void *a) {
  Job *j = a;
  pin(j->cpu);                                 /* 绑在第 cpu 号逻辑处理器上，免得内核
                                                  把两条线程放到同一个物理核的一对同胞上 */
  j->out = hits(j->lo, j->hi);
  return NULL;
}

/* 先由一条线程算完 [0, ser)，再把 [ser, ser+par) 切给 n 条线程。n 为 0 表示全部串行。*/
static double timed(long ser, long par, int n, long *sum) {
  pthread_t th[16];
  Job job[16];
  double t0 = now();
  long s = hits(0, ser);                       /* 串行段：谁也帮不上忙的那一部分 */
  if (n == 0) s += hits(ser, ser + par);
  else {
    for (int i = 0; i < n; i++)
      job[i] = (Job){ ser + par * i / n, ser + par * (i + 1) / n, 0, i % 4 };
    for (int i = 0; i < n; i++) pthread_create(&th[i], NULL, part, &job[i]);
    for (int i = 0; i < n; i++) pthread_join(th[i], NULL);
    for (int i = 0; i < n; i++) s += job[i].out;
  }
  double t = now() - t0;
  *sum = s;
  return t;
}

#define NCFG 7                                 /* 一次扫描里最多几个配置 */

int main(int argc, char **argv) {
  const char *mode = argc > 1 ? argv[1] : "strong";
  long h1 = 0, hp = 0;
  double b1[NCFG], bp[NCFG];
  int same = 1;
  for (int k = 0; k < NCFG; k++) b1[k] = bp[k] = 1e18;
  if (!strcmp(mode, "strong")) {
    int p = argc > 2 ? atoi(argv[2]) : 4;
    const double fs[NCFG] = { 0.0, 0.01, 0.02, 0.05, 0.10, 0.20, 0.50 };
    /* 各个串行比例、串行的一轮与并行的一轮全都交错着测，机器上别的负载对它们影响相同 */
    for (int r = 0; r < ROUNDS; r++)
      for (int k = 0; k < NCFG; k++) {
        long ser = (long)(fs[k] * (double)NBASE), par = NBASE - ser;
        double a = timed(ser, par, 0, &h1), b = timed(ser, par, p, &hp);
        if (a < b1[k]) b1[k] = a;
        if (b < bp[k]) bp[k] = b;
        same &= h1 == hp;
      }
    double sigma = b1[0] / bp[0];              /* 串行比例为零时并行段实得的加速比 */
    printf("mode=strong p=%d sigma=%.2f\n", p, sigma);
    for (int k = 0; k < NCFG; k++)
      printf("f=%.2f hits=%ld same=%d t1=%.4f tp=%.4f s=%.2f amdahl_p=%.2f amdahl_s=%.2f\n",
             fs[k], h1, same, b1[k], bp[k], b1[k] / bp[k], 1 / (fs[k] + (1 - fs[k]) / p),
             1 / (fs[k] + (1 - fs[k]) / sigma));
  } else {
    double f = (argc > 2 ? atof(argv[2]) : 5.0) / 100;
    long ser = (long)(f * (double)NBASE), par0 = NBASE - ser;
    for (int r = 0; r < ROUNDS; r++)
      for (int p = 1; p <= 4; p++) {           /* 并行段的规模随线程数一起放大 */
        long par = par0 * p;
        double a = timed(ser, par, 0, &h1);    /* 同样的总工作量交给一条执行流要多久 */
        double b = timed(ser, par, p, &hp);
        if (a < b1[p - 1]) b1[p - 1] = a;
        if (b < bp[p - 1]) bp[p - 1] = b;
        same &= h1 == hp;
      }
    printf("mode=weak f=%.2f\n", f);
    for (int p = 1; p <= 4; p++)
      printf("p=%d same=%d t1=%.4f tp=%.4f s=%.2f gustafson=%.2f\n", p, same, b1[p - 1],
             bp[p - 1], b1[p - 1] / bp[p - 1], p + (1 - p) * f);
  }
  return 0;
}
