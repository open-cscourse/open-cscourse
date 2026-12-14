/* 第 1 步：归约。线性累加的深度是 n-1，两两相加的树形归约深度是 log2(n)，工作量一样。
   输出：一行结果对照，再按线程数各一行。*/
#include "prim.h"

#define N (1L << 23)                           /* 8388608 个单精度数，32 MiB，装得进三级缓存 */
static float *a;

typedef struct { long lo, hi; int id, tree; float out; } Part;

static void *reducer(void *x) {
  Part *p = x;
  pin(p->id);
  p->out = p->tree ? treesum(a, p->lo, p->hi) : linsum(a + p->lo, p->hi - p->lo);
  return NULL;
}

/* p 条线程各归约一段，段和再按树合并：深度是 n/p + log2(p)，工作量始终是 n-1 次加法。*/
static double once(int p, int tree, float *res) {
  Part q[MAXTHR];
  for (int i = 0; i < p; i++) q[i] = (Part){ N * i / p, N * (i + 1) / p, i, tree, 0 };
  double t0 = now();
  para(p, reducer, q, sizeof q[0]);
  float part[MAXTHR];
  for (int i = 0; i < p; i++) part[i] = q[i].out;
  *res = treesum(part, 0, p);
  return now() - t0;
}

int main(void) {
  a = malloc(sizeof *a * N);
  for (long i = 0; i < N; i++) a[i] = 1.0f / (float)(i + 1);   /* 项横跨七个数量级 */
  pin(0);
  float lin = 0, tre = 0;
  double t[2][MAXTHR + 1][ROUNDS];
  int same = 1;
  for (int r = 0; r < ROUNDS; r++)
    for (int p = 1; p <= MAXTHR; p++)
      for (int k = 0; k < 2; k++) {
        float v;
        t[k][p][r] = once(p, k, &v);
        if (k == 0 && p == 1) lin = v;
        if (k == 1) {
          if (p == 1) tre = v;
          else if (v != tre) same = 0;          /* 树形归约的结果与线程数无关 */
        }
      }
  double kahan = 0, c = 0;
  for (long i = 0; i < N; i++) {                /* 用补偿求和算出参照值，见 2.1.2 */
    double y = (double)a[i] - c, s = kahan + y;
    c = (s - kahan) - y;
    kahan = s;
  }
  printf("n=%ld same=%d lin=%.9g tree=%.9g ref=%.9g relerr_lin=%.3e relerr_tree=%.3e\n",
         N, same, (double)lin, (double)tre, kahan,
         fabs((double)lin - kahan) / kahan, fabs((double)tre - kahan) / kahan);
  double l1 = best(t[0][1], ROUNDS), r1 = best(t[1][1], ROUNDS);
  for (int p = 1; p <= MAXTHR; p++) {
    double bl = best(t[0][p], ROUNDS), br = best(t[1][p], ROUNDS);
    printf("p=%d lin=%.6f tree=%.6f su_lin=%.4f su_tree=%.4f gbs=%.2f\n",
           p, bl, br, l1 / bl, r1 / br, 4.0 * (double)N / br / 1e9);
  }
  return 0;
}
