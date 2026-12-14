/* 第 4 步：用映射、扫描、散布拼出按条件筛选的紧致化，与手写的一重循环对照。
   手写版一遍扫描就地写出；原语版要先映射出标志、再扫描出位置、最后散布，
   两个中间数组各 32 MiB。把扫描的下行与散布并到一起可以省掉一遍。
   输出：手写一行，原语版按线程数各一行。*/
#include "prim.h"

#define N (1L << 23)
static float *a, *out, *ref;
static int32_t *flag, *pos;
static long base[MAXTHR], cnt[MAXTHR];

static inline int keep(float x) { return x > 0.5f; }           /* 大约留下一半 */

/* 手写版：一个游标，一遍扫描，没有中间数组。*/
static long compact_serial(const float *x, float *y, long n) {
  long k = 0;
  for (long i = 0; i < n; i++) if (keep(x[i])) y[k++] = x[i];
  return k;
}

typedef struct { long lo, hi; int id, phase, fused; } Seg;

static void *stage(void *v) {
  Seg *s = v;
  pin(s->id);
  if (s->phase == 0) {                         /* 映射：算出标志，顺便数出本段留下几个 */
    long c = 0;
    for (long i = s->lo; i < s->hi; i++) { flag[i] = keep(a[i]); c += flag[i]; }
    cnt[s->id] = c;
  } else if (s->phase == 1) {                  /* 扫描：本段标志的排除式前缀和即输出位置 */
    long k = base[s->id];
    for (long i = s->lo; i < s->hi; i++) { pos[i] = (int32_t)k; k += flag[i]; }
  } else if (s->phase == 2) {                  /* 散布：按位置把留下的元素写出去 */
    for (long i = s->lo; i < s->hi; i++) if (flag[i]) out[pos[i]] = a[i];
  } else {                                     /* 把扫描的下行与散布并成一趟 */
    long k = base[s->id];
    for (long i = s->lo; i < s->hi; i++) if (flag[i]) out[k++] = a[i];
  }
  return NULL;
}

static double compact_prim(int p, int fused, long *total) {
  Seg s[MAXTHR];
  double t0 = now();
  for (int i = 0; i < p; i++) s[i] = (Seg){ N * i / p, N * (i + 1) / p, i, 0, fused };
  para(p, stage, s, sizeof s[0]);
  long k = 0;
  for (int i = 0; i < p; i++) { base[i] = k; k += cnt[i]; }
  for (int ph = fused ? 3 : 1; ph <= (fused ? 3 : 2); ph++) {
    for (int i = 0; i < p; i++) s[i].phase = ph;
    para(p, stage, s, sizeof s[0]);
  }
  *total = k;
  return now() - t0;
}

int main(void) {
  a = malloc(sizeof *a * N);
  out = malloc(sizeof *out * N);
  ref = malloc(sizeof *ref * N);
  flag = malloc(sizeof *flag * N);
  pos = malloc(sizeof *pos * N);
  for (long i = 0; i < N; i++) a[i] = (float)(mix((uint64_t)i) >> 40) / 16777216.0f;
  pin(0);
  long nref = compact_serial(a, ref, N), k = 0;
  int same = 1;
  for (int f = 0; f < 2; f++)
    for (int p = 1; p <= MAXTHR; p *= 2) {
      memset(out, 0, sizeof *out * N);
      compact_prim(p, f, &k);
      if (k != nref || memcmp(out, ref, sizeof *out * (size_t)nref) != 0) same = 0;
    }
  double ts[ROUNDS], t[2][3][ROUNDS];
  for (int r = 0; r < ROUNDS; r++) {
    double t0 = now();
    compact_serial(a, ref, N);
    ts[r] = now() - t0;
    for (int f = 0; f < 2; f++)
      for (int j = 0; j < 3; j++) t[f][j][r] = compact_prim(1 << j, f, &k);
  }
  double s = best(ts, ROUNDS);
  printf("n=%ld kept=%ld same=%d serial=%.6f ns=%.3f\n", N, nref, same, s, 1e9 * s / (double)N);
  for (int f = 0; f < 2; f++)
    for (int j = 0; j < 3; j++) {
      double b = best(t[f][j], ROUNDS);
      printf("kind=%s p=%d t=%.6f ratio=%.3f\n", f ? "fused" : "three", 1 << j, b, b / s);
    }
  return 0;
}
