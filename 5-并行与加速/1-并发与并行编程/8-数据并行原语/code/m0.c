/* 第 0 步：映射。每个元素各算各的，工作量 O(n)、深度 O(1)。
   输出：一行 check，再按线程数各一行 p= t= speedup=。*/
#include "prim.h"

#define N (1L << 23)                           /* 8388608 个单精度数，32 MiB */
static float *in, *out;

/* 作用在一个元素上的函数：八次乘加，彼此前后相依，但与别的元素毫无关系。*/
static inline float fmap(float x) {
  float y = 0.0f;
  for (int k = 7; k >= 0; k--) y = y * x + (float)(k + 1);
  return y;
}

typedef struct { long lo, hi; int id; } Seg;

static void *mapper(void *a) {
  Seg *s = a;
  pin(s->id);
  for (long i = s->lo; i < s->hi; i++) out[i] = fmap(in[i]);   /* 按元素独立，无须同步 */
  return NULL;
}

static double once(int p) {                    /* 用 p 条线程做一遍映射，返回耗时 */
  Seg s[MAXTHR];
  for (int i = 0; i < p; i++) s[i] = (Seg){ N * i / p, N * (i + 1) / p, i };
  double t0 = now();
  para(p, mapper, s, sizeof s[0]);
  return now() - t0;
}

int main(void) {
  in = malloc(sizeof *in * N);
  out = malloc(sizeof *out * N);
  for (long i = 0; i < N; i++) in[i] = 0.5f + 0.5f * (float)(mix((uint64_t)i) >> 40) / 16777216.0f;
  pin(0);
  once(1);
  float ref = treesum(out, 0, N);
  int same = 1;
  double t[MAXTHR + 1][ROUNDS];
  for (int r = 0; r < ROUNDS; r++)              /* 几种线程数交错着测，减小机器波动的影响 */
    for (int p = 1; p <= MAXTHR; p++) {
      memset(out, 0, sizeof *out * N);
      t[p][r] = once(p);
      if (treesum(out, 0, N) != ref) same = 0;
    }
  printf("n=%ld same=%d ref=%.9g\n", N, same, (double)ref);
  double t1 = best(t[1], ROUNDS);
  for (int p = 1; p <= MAXTHR; p++) {
    double b = best(t[p], ROUNDS);
    printf("p=%d t=%.6f speedup=%.4f ns=%.4f\n", p, b, t1 / b, 1e9 * b / (double)N);
  }
  return 0;
}
