/* 第 2 步：扫描。串行前缀和每一项都要等上一项，深度 n-1；工作高效的两趟算法先自底向上
   算每段的部分和，再自顶向下把段的基值散播回去，加法次数 2n 而深度降到 n/p + log2(p)。
   上行那一趟是一次归约，可以用多个累加器打散依赖链；下行那一趟是一条链，打不散。
   输出：先一行 fixed，再每个规模两行，kind=chain 的上行用一个累加器，kind=multi 的用八个。*/
#include "prim.h"

#define NMAX (1L << 23)                        /* 项取 1、2、3，部分和至多 2^24，单精度能精确表示 */
static float *in, *out, *ref;
static long n;
static float base[MAXTHR];

/* 串行包含式扫描：out[i] = out[i-1] + in[i]，一条长度为 n 的依赖链。*/
static void scan_serial(const float *x, float *y, long m) {
  float s = 0;
  for (long i = 0; i < m; i++) { s += x[i]; y[i] = s; }
}

/* 八个累加器各管一路，最后按固定的次序合并：加法次数不变，深度降到 m/8 加 3。*/
static float sum8(const float *x, long m) {
  float s[8] = { 0, 0, 0, 0, 0, 0, 0, 0 }, r = 0;
  long i = 0;
  for (; i + 8 <= m; i += 8)
    for (int k = 0; k < 8; k++) s[k] += x[i + k];
  for (; i < m; i++) r += x[i];
  return ((s[0] + s[1]) + (s[2] + s[3])) + ((s[4] + s[5]) + (s[6] + s[7])) + r;
}

typedef struct { long lo, hi; int id, phase, multi; float sum; } Chunk;

static void *sweep(void *a) {
  Chunk *c = a;
  pin(c->id);
  if (c->phase == 0) {                         /* 上行：只求本段的和，不写输出 */
    c->sum = c->multi ? sum8(in + c->lo, c->hi - c->lo) : linsum(in + c->lo, c->hi - c->lo);
  } else {                                     /* 下行：以前面各段的和为初值扫描本段 */
    float s = base[c->id];
    for (long i = c->lo; i < c->hi; i++) { s += in[i]; out[i] = s; }
  }
  return NULL;
}

static double scan_two_pass(int p, int multi) {
  Chunk c[MAXTHR];
  double t0 = now();
  for (int i = 0; i < p; i++) c[i] = (Chunk){ n * i / p, n * (i + 1) / p, i, 0, multi, 0 };
  para(p, sweep, c, sizeof c[0]);
  float s = 0;                                 /* 段和的排除式扫描，只有 p 项，串行做掉 */
  for (int i = 0; i < p; i++) { base[i] = s; s += c[i].sum; }
  for (int i = 0; i < p; i++) c[i].phase = 1;
  para(p, sweep, c, sizeof c[0]);
  return now() - t0;
}

static void *idle(void *a) { pin(((Chunk *)a)->id); return NULL; }

int main(void) {
  in = malloc(sizeof *in * NMAX);
  out = malloc(sizeof *out * NMAX);
  ref = malloc(sizeof *ref * NMAX);
  for (long i = 0; i < NMAX; i++) in[i] = (float)(i % 3 + 1);
  pin(0);
  Chunk c[MAXTHR];
  for (int i = 0; i < MAXTHR; i++) c[i] = (Chunk){ 0, 0, i, 0, 0, 0 };
  double f[3][ROUNDS];                         /* 两趟一共开两次线程再汇合两次的固定开销 */
  for (int r = 0; r < ROUNDS; r++)
    for (int k = 0; k < 3; k++) {
      int p = 1 << k;
      double t0 = now();
      para(p, idle, c, sizeof c[0]);
      para(p, idle, c, sizeof c[0]);
      f[k][r] = now() - t0;
    }
  printf("fixed1=%.2f fixed2=%.2f fixed4=%.2f\n",
         1e6 * best(f[0], ROUNDS), 1e6 * best(f[1], ROUNDS), 1e6 * best(f[2], ROUNDS));
  for (long m = 1024; m <= NMAX; m *= 2) {
    n = m;
    double t[2][3][ROUNDS], ts[ROUNDS];
    int same = 1;
    scan_serial(in, ref, n);                   /* 先单独验一遍正确性，计时的那几轮不再清零 */
    for (int mu = 0; mu < 2; mu++)
      for (int k = 0; k < 3; k++) {
        memset(out, 0, sizeof *out * n);
        scan_two_pass(1 << k, mu);
        if (memcmp(out, ref, sizeof *out * n) != 0) same = 0;
      }
    for (int r = 0; r < ROUNDS; r++) {
      double t0 = now();
      scan_serial(in, ref, n);
      ts[r] = now() - t0;
      for (int mu = 0; mu < 2; mu++)
        for (int k = 0; k < 3; k++) t[mu][k][r] = scan_two_pass(1 << k, mu);
    }
    double s = best(ts, ROUNDS);
    for (int mu = 0; mu < 2; mu++)
      printf("n=%ld kind=%s same=%d serial=%.9f p1=%.9f p2=%.9f p4=%.9f work=%.3f su2=%.4f su4=%.4f\n",
             n, mu ? "multi" : "chain", same, s, best(t[mu][0], ROUNDS), best(t[mu][1], ROUNDS),
             best(t[mu][2], ROUNDS), best(t[mu][0], ROUNDS) / s,
             s / best(t[mu][1], ROUNDS), s / best(t[mu][2], ROUNDS));
  }
  return 0;
}
