/* 第 1 步：用内建函数（intrinsics）手写向量版本。编译选项见 test.py：
   -O2 -mavx2 -mfma -ffp-contract=off。-ffp-contract=off 不许编译器把乘加合成
   一条 FMA 指令，这样标量版与第 0 步的 -O2 版做的是同一串运算，比较才干净；
   显式写出的 _mm256_fmadd_pd 不受它影响。*/
#include "vec.h"
#include <immintrin.h>

/* 标量版，与第 0 步的循环逐字相同，作为本步各版本的基准 */
static double sum_scalar(const double *a, long n) {
  double s = 0;
  for (long i = 0; i < n; i++) s += horner(a[i]);
  return s;
}

/* 四条车道的部分和合成一个数：先把高 128 位取出来与低 128 位相加，
   再把剩下的两个数水平相加。向量指令集没有“把一个寄存器里的元素全加起来”这种操作。*/
static inline double hsum256(__m256d v) {
  __m128d p = _mm_add_pd(_mm256_castpd256_pd128(v), _mm256_extractf128_pd(v, 1));
  return _mm_cvtsd_f64(_mm_hadd_pd(p, p));
}

/* 128 位：一条 SSE2 指令同时算 2 个样本 */
static double sum_sse(const double *a, long n) {
  __m128d s = _mm_setzero_pd();
  long i = 0;
  for (; i + 2 <= n; i += 2) {
    __m128d x = _mm_loadu_pd(a + i), v = _mm_set1_pd(1.0 / TERMS);
    for (int k = TERMS - 1; k >= 1; k--)
      v = _mm_add_pd(_mm_mul_pd(v, x), _mm_set1_pd(1.0 / k));
    s = _mm_add_pd(s, v);
  }
  double r = _mm_cvtsd_f64(_mm_hadd_pd(s, s));
  for (; i < n; i++) r += horner(a[i]);        /* 尾部：不够一个向量宽度的那几个 */
  return r;
}

/* 256 位：一条 AVX 指令同时算 4 个样本。align 为真时用要求 32 字节对齐的装载指令 */
static double sum_avx(const double *a, long n, int align) {
  __m256d s = _mm256_setzero_pd();
  long i = 0;
  for (; i + 4 <= n; i += 4) {
    __m256d x = align ? _mm256_load_pd(a + i) : _mm256_loadu_pd(a + i);
    __m256d v = _mm256_set1_pd(1.0 / TERMS);
    for (int k = TERMS - 1; k >= 1; k--)
      v = _mm256_add_pd(_mm256_mul_pd(v, x), _mm256_set1_pd(1.0 / k));
    s = _mm256_add_pd(s, v);
  }
  double r = hsum256(s);
  for (; i < n; i++) r += horner(a[i]);
  return r;
}

/* 把乘和加合成一条 FMA 指令，指令条数减半 */
static double sum_fma(const double *a, long n) {
  __m256d s = _mm256_setzero_pd();
  long i = 0;
  for (; i + 4 <= n; i += 4) {
    __m256d x = _mm256_load_pd(a + i), v = _mm256_set1_pd(1.0 / TERMS);
    for (int k = TERMS - 1; k >= 1; k--)
      v = _mm256_fmadd_pd(v, x, _mm256_set1_pd(1.0 / k));
    s = _mm256_add_pd(s, v);
  }
  double r = hsum256(s);
  for (; i < n; i++) r += horner(a[i]);
  return r;
}

/* 一轮同时算四组，四个秦九韶链互不依赖，用来填满乘加部件的流水线 */
static double sum_fma4(const double *a, long n) {
  __m256d s = _mm256_setzero_pd();
  long i = 0;
  for (; i + 16 <= n; i += 16) {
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
  for (; i < n; i++) r += horner(a[i]);
  return r;
}

int main(void) {
  pin(0);
  double *raw = aligned_alloc(64, ((size_t)NS + 4) * sizeof(double));
  double *shifted = aligned_alloc(64, ((size_t)NS + 4) * sizeof(double));
  if (!raw || !shifted) return 2;
  double *a = raw, *b = shifted + 1, h = 0.5 / (double)NS;   /* b 装同样的样本，基址差 8 个字节 */
  for (long i = 0; i < NS; i++) a[i] = b[i] = ((double)i + 0.5) * h;

  /* 尾部检查：长度不是向量宽度的整数倍时，向量版与标量版仍要算出同一个数 */
  double t1 = sum_scalar(a, NS - 3), t2 = sum_avx(a, NS - 3, 0);
  printf("tailchk=%d nz=%ld\n", fabs(t1 - t2) < 1e-6, NS - 3);

  const char *name[7] = { "scalar", "sse", "avx", "fma", "fma4", "loadu", "unaligned" };
  double best[7], val[7];
  for (int m = 0; m < 7; m++) best[m] = 1e9;
  for (int r = 0; r < ROUNDS; r++)                     /* 七种写法交错着测，各取最快的一轮 */
    for (int m = 0; m < 7; m++) {
      double t = now(), v = 0;
      switch (m) {
        case 0: v = sum_scalar(a, NS); break;
        case 1: v = sum_sse(a, NS); break;
        case 2: v = sum_avx(a, NS, 1); break;
        case 3: v = sum_fma(a, NS); break;
        case 4: v = sum_fma4(a, NS); break;
        case 5: v = sum_avx(a, NS, 0); break;
        case 6: v = sum_avx(b, NS, 0); break;          /* 同样的数据，基址差 8 个字节 */
      }
      t = now() - t;
      if (t < best[m]) best[m] = t, val[m] = v;
    }
  for (int m = 0; m < 7; m++)
    printf("mode=%s wall=%.5f speedup=%.2f val=%.14f err=%.3e\n",
           name[m], best[m], best[0] / best[m], val[m] * STEP, val[m] * STEP - LI2_HALF);
  free(raw);
  free(shifted);
  return 0;
}
