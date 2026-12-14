/* 第 2 步：压缩行存储的稀疏矩阵向量乘。每个非零元只做一次乘加，却要读一个值和一个列下标，
   算术强度因此只有每字节 0.25 次浮点运算，是访存受限的；各行非零元个数不等又带来负载不均。
   对比按行平均划分与按非零元平均划分。用法：./s2 [线程数]  */
#include "alg.h"

#define NROW (1L << 20)                        /* 一百多万行 */
#define BAND 4096                              /* 列下标落在对角线附近这么宽的带里 */
#define ROUNDS 5

static long *rowstart;                         /* 第 r 行的非零元在 val 与 col 里从哪里开始 */
static int32_t *col;
static float *val, *x, *y, *yref;
static long nnz;
static int nthr;
static long lo_row[MAXTHR + 1];
static double busy[MAXTHR];

/* 一行的点积：按列下标聚集被乘的向量元素，乘加累计。聚集的访存代价见 5.1.8。
   一个累加器时相邻两次乘加前后相依，这一行有多少个非零元就是多长的一条依赖链。*/
static float row_dot(long r) {
  float s = 0;
  for (long k = rowstart[r]; k < rowstart[r + 1]; k++) s += val[k] * x[col[k]];
  return s;
}

/* 同一行的点积，四个累加器轮流收结果，相邻四次乘加互不依赖。办法与 5.1.8 的 sum8 相同。*/
static float row_dot4(long r) {
  float a[4] = { 0, 0, 0, 0 };
  long k = rowstart[r], e = rowstart[r + 1];
  for (; k + 4 <= e; k += 4)
    for (int j = 0; j < 4; j++) a[j] += val[k + j] * x[col[k + j]];
  for (; k < e; k++) a[0] += val[k] * x[col[k]];
  return (a[0] + a[1]) + (a[2] + a[3]);
}

static volatile float sink;

static void *spmv(void *a) {
  Seg *s = a;
  pin(s->cpu);
  double t0 = now();
  if (s->phase == 0) {
    for (long r = lo_row[s->id]; r < lo_row[s->id + 1]; r++) y[r] = row_dot(r);
  } else if (s->phase == 2) {
    for (long r = lo_row[s->id]; r < lo_row[s->id + 1]; r++) y[r] = row_dot4(r);
  } else {                                     /* 纯顺序读：同样多的字节，八个累加器打散依赖链 */
    long m = 2 * nnz, a0 = m * s->id / nthr, a1 = m * (s->id + 1) / nthr;
    float acc[8] = { 0, 0, 0, 0, 0, 0, 0, 0 };
    long i = a0;
    for (; i + 8 <= a1; i += 8)
      for (int k = 0; k < 8; k++) acc[k] += val[i + k];
    for (; i < a1; i++) acc[0] += val[i];
    sink = acc[0] + acc[1] + acc[2] + acc[3] + acc[4] + acc[5] + acc[6] + acc[7];
  }
  busy[s->id] = now() - t0;
  return NULL;
}

/* 按行平均划分：每条线程拿到同样多的行，各行的非零元个数不等时负载就不均。*/
static void split_rows(int p) {
  for (int i = 0; i <= p; i++) lo_row[i] = NROW * i / p;
}

/* 按非零元平均划分：在 rowstart 上二分，找出使前缀非零元数最接近 nnz·i/p 的那一行。*/
static void split_nnz(int p) {
  lo_row[0] = 0;
  lo_row[p] = NROW;
  for (int i = 1; i < p; i++) {
    long want = nnz * i / p, a = 0, b = NROW;
    while (a < b) {
      long m = (a + b) / 2;
      if (rowstart[m] < want) a = m + 1; else b = m;
    }
    lo_row[i] = a;
  }
}

/* 两种非零元分布。hub：前 1/256 的行每行 4096 个非零元，其余每行 8 个，稠密的行挤在开头，
   这是按度数排过序的幂律图的样子；rand：每行 1 到 47 个非零元，稠密的行均匀散布在全矩阵。*/
static void build(int clustered) {
  long k = 0;
  for (long r = 0; r < NROW; r++) {
    rowstart[r] = k;
    k += clustered ? (r < NROW / 256 ? 4096 : 8) : (long)(mix((uint64_t)r) % 47 + 1);
  }
  rowstart[NROW] = k;
  nnz = k;
  for (long r = 0; r < NROW; r++)
    for (long j = rowstart[r]; j < rowstart[r + 1]; j++) {
      long c = r + (long)(mix((uint64_t)j * 31 + 7) % (2 * BAND)) - BAND;
      col[j] = (int32_t)(c < 0 ? -c : (c >= NROW ? 2 * NROW - c - 2 : c));
      val[j] = (float)(1.0 + (double)(mix((uint64_t)j) % 1024) / 1024.0);
    }
  for (long i = 0; i < NROW; i++) x[i] = (float)(1.0 + (double)(mix((uint64_t)i * 7) % 256) / 256.0);
}

int main(int argc, char **argv) {
  int p = argc > 1 ? atoi(argv[1]) : 2;
  nthr = p;
  rowstart = malloc((NROW + 1) * sizeof *rowstart);
  col = malloc(25 * NROW * sizeof *col);
  val = malloc(25 * NROW * sizeof *val);
  x = malloc(NROW * sizeof *x);
  y = malloc(NROW * sizeof *y);
  yref = malloc(NROW * sizeof *yref);
  if (!rowstart || !col || !val || !x || !y || !yref) return 1;

  double *dref = malloc(NROW * sizeof *dref);
  if (!dref) return 1;

  for (int clustered = 1; clustered >= 0; clustered--) {
    build(clustered);
    for (long r = 0; r < NROW; r++) {          /* 双精度参照值，各种展开方式都按相对误差核对 */
      double s = 0;
      for (long k = rowstart[r]; k < rowstart[r + 1]; k++) s += (double)val[k] * x[col[k]];
      dref[r] = s;
    }
    double base[2] = { 1e18, 1e18 }, best[2][2], imb[2][2], str = 1e18;
    long rowmax[2] = { 0, 0 };
    int same[2][2];
    for (int u = 0; u < 2; u++)
      for (int h = 0; h < 2; h++) { best[u][h] = 1e18; imb[u][h] = 0; same[u][h] = 1; }
    for (int r = 0; r < ROUNDS; r++) {
      Seg arg[MAXTHR];
      for (int u = 0; u < 2; u++) {            /* 串行基准：一个累加器与四个累加器各测一次 */
        split_rows(1);
        nthr = 1;
        arg[0] = (Seg){ 0, 0, u ? 2 : 0, NULL };
        double t0 = now();
        para(1, spmv, arg);
        double t = now() - t0;
        if (t < base[u]) base[u] = t;
      }
      nthr = p;
      for (int i = 0; i < p; i++) arg[i] = (Seg){ i, i, 1, NULL };
      double t0 = now();
      para(p, spmv, arg);
      double ts = now() - t0;
      if (ts < str) str = ts;
      for (int u = 0; u < 2; u++)
        for (int how = 0; how < 2; how++) {
          if (how == 0) split_rows(p); else split_nnz(p);
          for (int i = 0; i < p; i++) arg[i] = (Seg){ i, i, u ? 2 : 0, NULL };
          memset(y, 0, NROW * sizeof *y);
          t0 = now();
          para(p, spmv, arg);
          double t = now() - t0;
          for (long q = 0; q < NROW; q++)
            if (fabs(y[q] - dref[q]) > 1e-4 * fabs(dref[q])) same[u][how] = 0;
          if (t < best[u][how]) {
            best[u][how] = t;
            double sum = 0, mx = 0;
            for (int i = 0; i < p; i++) { sum += busy[i]; if (busy[i] > mx) mx = busy[i]; }
            imb[u][how] = mx * p / sum;
            rowmax[how] = 0;
            for (int i = 0; i < p; i++) {
              long c = rowstart[lo_row[i + 1]] - rowstart[lo_row[i]];
              if (c > rowmax[how]) rowmax[how] = c;
            }
          }
        }
    }
    printf("matrix=%s nrow=%ld nnz=%ld bytes/nnz=8 flops/byte=0.250 stream%d=%.4f streamgb=%.2f"
           " roofgflops=%.2f\n", clustered ? "hub" : "rand", (long)NROW, nnz, p, str,
           8e-9 * (double)nnz / str, 0.25 * 8e-9 * (double)nnz / str);
    for (int u = 0; u < 2; u++)
      printf("acc=%d serial=%.4f ns/nnz=%.2f gflops=%.2f gbytes=%.2f\n", u ? 4 : 1, base[u],
             1e9 * base[u] / (double)nnz, 2e-9 * (double)nnz / base[u],
             8e-9 * (double)nnz / base[u]);
    for (int u = 0; u < 2; u++)
      for (int how = 0; how < 2; how++)
        printf("p=%d acc=%d split=%s t=%.4f speedup=%.2f same=%d imbal=%.2f maxpart=%.3f"
               " gbytes=%.2f\n", p, u ? 4 : 1, how ? "nnz" : "row", best[u][how],
               base[u] / best[u][how], same[u][how], imb[u][how],
               (double)rowmax[how] * p / (double)nnz, 8e-9 * (double)nnz / best[u][how]);
  }
  return 0;
}
