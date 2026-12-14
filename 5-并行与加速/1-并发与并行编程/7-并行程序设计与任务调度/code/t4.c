/* 第 4 步：用工作量与深度预测上界。计算图是 k 条互不相关的依赖链，每条 N/k 个节点，
   节点之间只有前后相继的一条边；总操作数（工作量）固定，最长依赖链（深度）等于总量除以 k。
   量实测时间是否落在 max(W/P, D) 与 W/P + D 之间。用法：./t4 [线程数]  */
#include "task.h"

#define NODES 131072L                           /* 计算图的节点总数，各个 k 下都一样 */
#define SPIN 256                               /* 一个节点里相继的乘加次数 */

static double tail[64];
static _Atomic long next_chain;
static int nchain;

static double node(double x) {                 /* 一个节点：一串前后相依的乘加，没法并行 */
  for (int i = 0; i < SPIN; i++) x = x * 0.9999999 + 1e-9;
  return x;
}

static double chain(int j) {                   /* 第 j 条链：N/k 个节点首尾相接 */
  double x = 1.0 + j;
  for (long s = 0; s < NODES / nchain; s++) x = node(x);
  return x;
}

static void *worker(void *a) {
  pin(*(int *)a);
  for (;;) {
    long j = atomic_fetch_add(&next_chain, 1);
    if (j >= nchain) break;
    tail[j] = chain((int)j);                   /* 链与链之间没有依赖，取到就做 */
  }
  return NULL;
}

static double run(int n, int k, double *out) {
  pthread_t th[8];
  int cpu[8];
  nchain = k;
  atomic_store(&next_chain, 0);
  double t0 = now();
  if (n == 1) {
    for (int j = 0; j < k; j++) tail[j] = chain(j);
  } else {
    for (int i = 0; i < n; i++) { cpu[i] = i; pthread_create(&th[i], NULL, worker, &cpu[i]); }
    for (int i = 0; i < n; i++) pthread_join(th[i], NULL);
  }
  double t = now() - t0;
  double s = 0;                                /* 最后把 k 条链的末端加起来，这一步深度 log k */
  for (int j = 0; j < k; j++) s += tail[j];
  *out = s;
  return t;
}

int main(int argc, char **argv) {
  int n = argc > 1 ? atoi(argv[1]) : 2;
  int ks[] = { 1, 2, 3, 4, 8, 16 }, nk = 6;
  double b1[6], bp[6], v1[6], vp[6];
  for (int k = 0; k < nk; k++) b1[k] = bp[k] = 1e18;
  for (int round = 0; round < ROUNDS; round++)
    for (int k = 0; k < nk; k++) {
      double o, t = run(1, ks[k], &o);
      if (t < b1[k]) { b1[k] = t; v1[k] = o; }
      t = run(n, ks[k], &o);
      if (t < bp[k]) { bp[k] = t; vp[k] = o; }
    }
  printf("p=%d nodes=%ld spin=%d\n", n, NODES, SPIN);
  for (int k = 0; k < nk; k++) {
    double W = b1[k], D = W / ks[k];            /* 工作量与深度都折算成串行时间 */
    double lo = fmax(W / n, D), hi = W / n + D;
    printf("k=%d w=%.4f d=%.4f t=%.4f speedup=%.2f same=%d lo=%.4f hi=%.4f in=%d"
           " cap=%.2f\n",
           ks[k], W, D, bp[k], W / bp[k], v1[k] == vp[k], lo, hi,
           bp[k] >= lo * 0.97 && bp[k] <= hi * 1.03, fmin(n, ks[k]) * 1.0);
  }
  return 0;
}
