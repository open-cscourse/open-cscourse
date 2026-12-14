/* 第 3 步：聚集与散布。按下标表取数与写数，代价由访存的局部性决定，不由算术决定；
   散布还要处理冲突，这里比原子加、每线程一份私有副本再合并、以及下标排好序之后的分段归约。
   输出：先 gather 的三种下标分布各一行，再 scatter 的三种办法各一行。*/
#include "prim.h"

#define N (1L << 23)                           /* 8388608 个元素，数据与下标表各 32 MiB */
#define BINS 256                               /* 散布的目标个数 */
#define BLK 1024                               /* 分块随机：下标落在本块这 4 KiB 之内 */

static float *data, *out;
static int32_t *idx;                           /* 聚集用的下标表，三种分布各生成一次 */
static int32_t *bin, *sbin;                    /* 散布的目标下标，sbin 是排好序的那一份 */
static _Atomic int acc[BINS];
static int priv[MAXTHR][BINS];
static int chk[BINS];

typedef struct { long lo, hi; int id; } Seg;

static void *gatherer(void *a) {
  Seg *s = a;
  pin(s->id);
  for (long i = s->lo; i < s->hi; i++) out[i] = data[idx[i]];   /* 一次聚集 */
  return NULL;
}

static void *atomizer(void *a) {
  Seg *s = a;
  pin(s->id);
  for (long i = s->lo; i < s->hi; i++)
    atomic_fetch_add_explicit(&acc[bin[i]], 1, memory_order_relaxed);
  return NULL;
}

static void *privater(void *a) {
  Seg *s = a;
  pin(s->id);
  int *b = priv[s->id];
  memset(b, 0, sizeof priv[0]);
  for (long i = s->lo; i < s->hi; i++) b[bin[i]]++;             /* 各写各的，无须同步 */
  return NULL;
}

/* 下标已按目标排好序时，同一个目标的元素连成一段，一遍扫描就能把每段加起来。*/
static void *segmenter(void *a) {
  Seg *s = a;
  pin(s->id);
  int *b = priv[s->id];
  memset(b, 0, sizeof priv[0]);
  long i = s->lo;
  while (i < s->hi) {
    int32_t k = sbin[i];
    int c = 0;
    while (i < s->hi && sbin[i] == k) { c++; i++; }
    b[k] += c;
  }
  return NULL;
}

static double once(int p, void *(*fn)(void *)) {
  Seg s[MAXTHR];
  for (int i = 0; i < p; i++) s[i] = (Seg){ N * i / p, N * (i + 1) / p, i };
  double t0 = now();
  para(p, fn, s, sizeof s[0]);
  return now() - t0;
}

static int merged(int p) {                     /* 合并各线程的私有副本，并与参照值比对 */
  for (int k = 0; k < BINS; k++) {
    int v = 0;
    for (int i = 0; i < p; i++) v += priv[i][k];
    if (v != chk[k]) return 0;
  }
  return 1;
}

int main(void) {
  data = malloc(sizeof *data * N);
  out = malloc(sizeof *out * N);
  idx = malloc(sizeof *idx * N);
  bin = malloc(sizeof *bin * N);
  sbin = malloc(sizeof *sbin * N);
  for (long i = 0; i < N; i++) data[i] = (float)i;
  for (long i = 0; i < N; i++) bin[i] = (int32_t)(mix((uint64_t)i + 7) % BINS);
  for (long i = 0; i < N; i++) chk[bin[i]]++;
  long w = 0;                                  /* 计数排序把同一个目标的元素排到一起 */
  for (int k = 0; k < BINS; k++)
    for (long c = 0; c < chk[k]; c++) sbin[w++] = k;
  pin(0);

  static const char *kind[3] = { "seq", "block", "rand" };
  double g[3][3][ROUNDS];
  for (int r = 0; r < ROUNDS; r++)
    for (int d = 0; d < 3; d++) {
      for (long i = 0; i < N; i++)
        idx[i] = d == 0 ? (int32_t)i
               : d == 1 ? (int32_t)(i / BLK * BLK + mix((uint64_t)i) % BLK)
                        : (int32_t)(mix((uint64_t)i) % (uint64_t)N);
      for (int k = 0; k < 3; k++) g[d][k][r] = once(1 << k, gatherer);
    }
  for (int d = 0; d < 3; d++)
    printf("gather=%s p1=%.6f p2=%.6f p4=%.6f ns1=%.3f ns2=%.3f su2=%.3f\n", kind[d],
           best(g[d][0], ROUNDS), best(g[d][1], ROUNDS), best(g[d][2], ROUNDS),
           1e9 * best(g[d][0], ROUNDS) / (double)N, 1e9 * best(g[d][1], ROUNDS) / (double)N,
           best(g[d][0], ROUNDS) / best(g[d][1], ROUNDS));

  static const char *how[3] = { "atomic", "private", "segment" };
  void *(*fn[3])(void *) = { atomizer, privater, segmenter };
  double s[3][3][ROUNDS];
  int ok = 1;
  for (int r = 0; r < ROUNDS; r++)
    for (int m = 0; m < 3; m++)
      for (int k = 0; k < 3; k++) {
        int p = 1 << k;
        if (m == 0) for (int b = 0; b < BINS; b++) atomic_store(&acc[b], 0);
        s[m][k][r] = once(p, fn[m]);
        if (m == 0) {
          for (int b = 0; b < BINS; b++) if (atomic_load(&acc[b]) != chk[b]) ok = 0;
        } else if (!merged(p)) ok = 0;
      }
  for (int m = 0; m < 3; m++)
    printf("scatter=%s ok=%d p1=%.6f p2=%.6f p4=%.6f ns1=%.3f ns4=%.3f su4=%.3f\n", how[m], ok,
           best(s[m][0], ROUNDS), best(s[m][1], ROUNDS), best(s[m][2], ROUNDS),
           1e9 * best(s[m][0], ROUNDS) / (double)N, 1e9 * best(s[m][2], ROUNDS) / (double)N,
           best(s[m][0], ROUNDS) / best(s[m][2], ROUNDS));
  return 0;
}
