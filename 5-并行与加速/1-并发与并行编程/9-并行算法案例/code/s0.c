/* 第 0 步：归并排序的派生汇合版。两个子问题互不依赖，可以派生出去；而归并那一步是串行的，
   它构成一条长度与 n 同阶的依赖链。扫粒度阈值看加速比，再逐级量出归并链的长度。
   用法：./s0 [线程数]  */
#include "fj.h"

#define LOGN 22
#define NELEM (1L << LOGN)                     /* 四百万个 32 位无符号整数，16 MiB */
#define ROUNDS 3

static uint32_t *src, *buf, *ref, *work;
static long grain;

typedef struct { uint32_t *a, *b; } Arg;

/* 派生汇合版：左右两半互不依赖，右半派生出去、左半自己做；归并仍然是串行的。*/
static void pmsort(uint32_t *a, uint32_t *b, long lo, long hi, Worker *w) {
  if (hi - lo <= CUT) { isort(a + lo, hi - lo); return; }
  long mid = lo + (hi - lo) / 2;
  if (hi - lo <= grain) {                      /* 阈值以下不再派生，整段自己做完 */
    msort(b, a, lo, mid);
    msort(b, a, mid, hi);
  } else {
    Arg arg = { b, a };
    Spawn s = { .lo = mid, .hi = hi, .aux = &arg, .done = 0 };
    fj_push(w, &s);                            /* 派生右半 */
    pmsort(b, a, lo, mid, w);                  /* 自己做左半 */
    fj_join(&s, w);
  }
  merge(b, lo, mid, hi, a);
}

static void fj_body(long lo, long hi, void *aux, Worker *w) {
  Arg *g = aux;
  pmsort(g->a, g->b, lo, hi, w);
}

static int sorted_same(const uint32_t *a) {
  for (long i = 0; i < NELEM; i++) if (a[i] != ref[i]) return 0;
  return 1;
}

static void fill(void) {
  for (long i = 0; i < NELEM; i++) src[i] = (uint32_t)mix((uint64_t)i * 2654435761u);
}

static double run_serial(void) {
  memcpy(work, src, NELEM * sizeof *work);
  memcpy(buf, src, NELEM * sizeof *buf);
  double t0 = now();
  msort(work, buf, 0, NELEM);
  return now() - t0;
}

/* 每次测量都现起现收工作线程：后台线程在没活时是自旋的，让它们活着会干扰串行基准。*/
static double run_par(int p, long g) {
  memcpy(work, src, NELEM * sizeof *work);
  memcpy(buf, src, NELEM * sizeof *buf);
  grain = g;
  fj_start(p);
  double t0 = now();
  pmsort(work, buf, 0, NELEM, &wk[0]);
  double t = now() - t0;
  fj_finish();
  return t;
}

/* 归并链的长度：关键路径上每一级都有一次串行归并，长度依次是 n、n/2、n/4……
   把每一级的归并单独计时再相加，就得到这个计算的深度里由归并贡献的那一部分。*/
static double merge_span(double *top) {
  double span = 0;
  for (long len = NELEM; len > CUT; len /= 2) {
    memcpy(work, src, (size_t)len * sizeof *work);
    memcpy(buf, src, (size_t)len * sizeof *buf);
    long mid = len / 2;
    msort(buf, work, 0, mid);                  /* 先把两段各自排好 */
    msort(buf, work, mid, len);
    memcpy(work, buf, (size_t)len * sizeof *work);
    double best = 1e18;
    for (int r = 0; r < 3; r++) {
      double t0 = now();
      merge(work, 0, mid, len, buf);
      double t = now() - t0;
      if (t < best) best = t;
    }
    if (len == NELEM) *top = best;
    span += best;
  }
  return span;
}

int main(int argc, char **argv) {
  int p = argc > 1 ? atoi(argv[1]) : 2;
  src = malloc(NELEM * sizeof *src);
  buf = malloc(NELEM * sizeof *buf);
  work = malloc(NELEM * sizeof *work);
  ref = malloc(NELEM * sizeof *ref);
  if (!src || !buf || !work || !ref) return 1;
  fill();
  memcpy(ref, src, NELEM * sizeof *ref);
  qsort(ref, NELEM, sizeof *ref, cmp_u32);

  long gs[] = { NELEM, NELEM / 4, NELEM / 16, NELEM / 64, NELEM / 256, NELEM / 1024,
                NELEM / 8192, CUT };
  int ng = (int)(sizeof gs / sizeof *gs);
  double base = 1e18, best[16];
  long sp[16], st[16];
  int same[16];
  for (int k = 0; k < ng; k++) { best[k] = 1e18; same[k] = 1; }
  for (int r = 0; r < ROUNDS; r++) {
    double t = run_serial();
    if (t < base) base = t;
    if (!sorted_same(work)) same[0] = 0;
    for (int k = 0; k < ng; k++) {
      t = run_par(p, gs[k]);
      if (!sorted_same(work)) same[k] = 0;
      if (t < best[k]) {
        best[k] = t;
        sp[k] = fj_spawns();
        st[k] = fj_steals();
      }
    }
  }
  double top = 0, span = merge_span(&top);
  printf("p=%d n=%ld serial=%.4f ns/elem=%.2f\n", p, (long)NELEM, base,
         1e9 * base / (double)NELEM);
  for (int k = 0; k < ng; k++)
    printf("grain=%ld t=%.4f speedup=%.2f same=%d tasks=%ld steals=%ld\n", gs[k], best[k],
           base / best[k], same[k], sp[k], st[k]);
  printf("topmerge=%.4f mergespan=%.4f spanfrac=%.3f parallelism=%.1f logn=%d\n", top, span,
         span / base, base / span, LOGN);
  return 0;
}
