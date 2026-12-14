/* 第 3 步：向量与线程一起上。编译：cc -O2 -mavx2 -mfma -ffp-contract=off -fopenmp。
   外层用 OpenMP 把样本分成等长的几段交给线程，每条线程在自己那一段上跑手写的
   AVX2 加 FMA 核，四个累加器轮流接收结果。两个维度各自的倍数见第 1、2 步。*/
#include "vec.h"
#include <immintrin.h>
#include <omp.h>

static double *a;

static inline double hsum256(__m256d v) {
  __m128d p = _mm_add_pd(_mm256_castpd256_pd128(v), _mm256_extractf128_pd(v, 1));
  return _mm_cvtsd_f64(_mm_hadd_pd(p, p));
}

static double block_scalar(long lo, long hi) {
  double s = 0;
  for (long i = lo; i < hi; i++) s += horner(a[i]);
  return s;
}

/* 与第 1 步的 fma4 逐字相同，只是作用在 [lo, hi) 这一段上 */
static double block_vec(long lo, long hi) {
  __m256d s = _mm256_setzero_pd();
  long i = lo;
  for (; i + 16 <= hi; i += 16) {
    __m256d x0 = _mm256_load_pd(a + i), x1 = _mm256_load_pd(a + i + 4);
    __m256d x2 = _mm256_load_pd(a + i + 8), x3 = _mm256_load_pd(a + i + 12);
    __m256d c = _mm256_set1_pd(1.0 / TERMS), v0 = c, v1 = c, v2 = c, v3 = c;
    for (int k = TERMS - 1; k >= 1; k--) {
      c = _mm256_set1_pd(1.0 / k);
      v0 = _mm256_fmadd_pd(v0, x0, c);
      v1 = _mm256_fmadd_pd(v1, x1, c);
      v2 = _mm256_fmadd_pd(v2, x2, c);
      v3 = _mm256_fmadd_pd(v3, x3, c);
    }
    s = _mm256_add_pd(s, _mm256_add_pd(_mm256_add_pd(v0, v1), _mm256_add_pd(v2, v3)));
  }
  double r = hsum256(s);
  for (; i < hi; i++) r += horner(a[i]);
  return r;
}

/* 把按元素的函数换成最便宜的一种：直接把样本加起来。每个元素只有一次加法，
   算术强度降到每 8 个字节一次运算，循环于是由数据到得多快决定。*/
static double block_plain(long lo, long hi) {
  double s = 0;
  for (long i = lo; i < hi; i++) s += a[i];
  return s;
}

static double block_plain_vec(long lo, long hi) {
  __m256d s0 = _mm256_setzero_pd(), s1 = s0, s2 = s0, s3 = s0;
  long i = lo;
  for (; i + 16 <= hi; i += 16) {
    s0 = _mm256_add_pd(s0, _mm256_load_pd(a + i));
    s1 = _mm256_add_pd(s1, _mm256_load_pd(a + i + 4));
    s2 = _mm256_add_pd(s2, _mm256_load_pd(a + i + 8));
    s3 = _mm256_add_pd(s3, _mm256_load_pd(a + i + 12));
  }
  double r = hsum256(_mm256_add_pd(_mm256_add_pd(s0, s1), _mm256_add_pd(s2, s3)));
  for (; i < hi; i++) r += a[i];
  return r;
}

#define NB 64                                    /* 把样本切成 64 段，每段等长 */
static double run(int nt, int kind) {
  double s = 0;
#pragma omp parallel for num_threads(nt) reduction(+ : s) schedule(static)
  for (int j = 0; j < NB; j++) {
    long lo = NS / NB * j, hi = lo + NS / NB;
    s += kind == 0 ? block_scalar(lo, hi) : kind == 1 ? block_vec(lo, hi)
       : kind == 2 ? block_plain(lo, hi) : block_plain_vec(lo, hi);
  }
  return s;
}

int main(void) {
  a = samples();
  double best[4][5], val[4][5];
  for (int v = 0; v < 4; v++)
    for (int p = 1; p <= 4; p++) best[v][p] = 1e9;
  for (int r = 0; r < ROUNDS; r++)               /* 各种配置交错着测，各取最快的一轮 */
    for (int v = 0; v < 4; v++)
      for (int p = 1; p <= 4; p++) {
        double t = now(), x = run(p, v);
        t = now() - t;
        if (t < best[v][p]) best[v][p] = t, val[v][p] = x;
      }
  const char *nm[4] = { "scalar", "vector", "plain", "plain_vector" };
  for (int v = 0; v < 4; v++)
    for (int p = 1; p <= 4; p++)
      printf("kind=%s p=%d wall=%.5f speedup=%.2f gbs=%.2f val=%.14f\n", nm[v], p,
             best[v][p], (v < 2 ? best[0][1] : best[2][1]) / best[v][p],
             (double)NS * 8.0 / best[v][p] / 1e9, val[v][p] * STEP);
  free(a);
  return 0;
}
