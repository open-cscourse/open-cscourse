/* 第 1 步：采样排序。先采样定出桶边界，把元素散布到各桶，各桶独立排序，最后首尾相接即可。
   关键路径上只剩下两遍扫描和一个桶的排序，不再有跨越整个数组的归并链。
   用法：./s1 [线程数]  */
#include "alg.h"

#define LOGN 22
#define NELEM (1L << LOGN)
#define MAXB 256
#define ROUNDS 3

static uint32_t *src, *inp, *out, *tmp, *ref;
static uint32_t pivot[MAXB];                   /* nb−1 个桶边界 */
static long cnt[MAXTHR][MAXB], wpos[MAXTHR][MAXB], bstart[MAXB + 1];
static double btime[MAXB];
static int nb, nthr;
static _Atomic long next_bucket;

/* 二分查找这个元素属于哪个桶：边界数组有序，桶号就是严格小于它的边界个数。*/
static int bucket_of(uint32_t v) {
  int lo = 0, hi = nb - 1;
  while (lo < hi) {
    int m = (lo + hi) / 2;
    if (v < pivot[m]) hi = m; else lo = m + 1;
  }
  return lo;
}

static void *stage(void *v) {
  Seg *s = v;
  pin(s->cpu);
  long lo = NELEM * s->id / nthr, hi = NELEM * (s->id + 1) / nthr;
  if (s->phase == 0) {                         /* 计数：本段各桶各有多少个元素 */
    memset(cnt[s->id], 0, sizeof cnt[0]);
    for (long i = lo; i < hi; i++) cnt[s->id][bucket_of(inp[i])]++;
  } else if (s->phase == 1) {                  /* 散布：按算好的位置把元素写进目标桶 */
    long p[MAXB];
    memcpy(p, wpos[s->id], sizeof p);
    for (long i = lo; i < hi; i++) out[p[bucket_of(inp[i])]++] = inp[i];
  } else {                                     /* 桶内排序：领一个桶，整个桶自己排完 */
    for (;;) {
      long k = atomic_fetch_add(&next_bucket, 1);
      if (k >= nb) break;
      long a = bstart[k], b = bstart[k + 1];
      double t0 = now();
      memcpy(tmp + a, out + a, (size_t)(b - a) * sizeof *tmp);
      msort(out + a, tmp + a, 0, b - a);
      btime[k] = now() - t0;
    }
  }
  return NULL;
}

/* 采样定边界：随机取 over×nb 个样本排好序，每隔 over 个取一个作为桶边界。
   取样越多，边界越接近真正的分位点，各桶的大小也就越接近 n/nb。*/
static void pick_pivots(int over, int uniform_pivots) {
  if (uniform_pivots) {                        /* 对照组：按值域等分，完全不看数据的分布 */
    for (int i = 0; i + 1 < nb; i++)
      pivot[i] = (uint32_t)((double)(i + 1) / nb * 4294967296.0);
    return;
  }
  int ns = over * nb;
  uint32_t *smp = malloc((size_t)ns * sizeof *smp);
  for (int i = 0; i < ns; i++) smp[i] = inp[mix((uint64_t)i * 7919 + 13) % (uint64_t)NELEM];
  qsort(smp, (size_t)ns, sizeof *smp, cmp_u32);
  for (int i = 0; i + 1 < nb; i++) pivot[i] = smp[(i + 1) * over];
  free(smp);
}

static double run(int p, int b, int over, int uniform_pivots, double *ph, double *mx) {
  nb = b;
  nthr = p;
  memcpy(inp, src, NELEM * sizeof *inp);
  Seg arg[MAXTHR];
  double t0 = now();
  pick_pivots(over, uniform_pivots);
  for (int ph_i = 0; ph_i < 3; ph_i++) {
    if (ph_i == 1) {                           /* 两个阶段之间：对计数矩阵做一次排除式前缀和 */
      long acc = 0;
      for (int k = 0; k < nb; k++) {
        bstart[k] = acc;
        for (int i = 0; i < p; i++) { wpos[i][k] = acc; acc += cnt[i][k]; }
      }
      bstart[nb] = acc;
    }
    if (ph_i == 2) atomic_store(&next_bucket, 0);
    for (int i = 0; i < p; i++) arg[i] = (Seg){ i, i, ph_i, NULL };
    double s0 = now();
    para(p, stage, arg);
    ph[ph_i] = now() - s0;
  }
  double t = now() - t0;
  *mx = 0;
  for (int k = 0; k < nb; k++) if (btime[k] > *mx) *mx = btime[k];
  return t;
}

static double maxbuck(void) {                  /* 最大的桶是平均桶的几倍 */
  long m = 0;
  for (int k = 0; k < nb; k++) if (bstart[k + 1] - bstart[k] > m) m = bstart[k + 1] - bstart[k];
  return (double)m * nb / (double)NELEM;
}

static int same_as_ref(void) {
  for (long i = 0; i < NELEM; i++) if (out[i] != ref[i]) return 0;
  return 1;
}

/* 偏斜的输入：全部元素挤在值域最低的 1/256 里，而分布本身仍然是均匀的。
   采样看得见这件事，按值域等分的边界看不见。*/
static uint32_t skewed(uint64_t i) { return (uint32_t)(mix(i * 2654435761u) & 0xFFFFFFu); }

int main(int argc, char **argv) {
  int p = argc > 1 ? atoi(argv[1]) : 2;
  src = malloc(NELEM * sizeof *src);
  inp = malloc(NELEM * sizeof *inp);
  out = malloc(NELEM * sizeof *out);
  tmp = malloc(NELEM * sizeof *tmp);
  ref = malloc(NELEM * sizeof *ref);
  if (!src || !inp || !out || !tmp || !ref) return 1;

  for (int dist = 0; dist < 2; dist++) {
    for (long i = 0; i < NELEM; i++)
      src[i] = dist ? skewed((uint64_t)i) : (uint32_t)mix((uint64_t)i * 2654435761u);
    memcpy(ref, src, NELEM * sizeof *ref);
    qsort(ref, NELEM, sizeof *ref, cmp_u32);
    struct Cfg { int b, over, range; } cfg[] = {
      { p, 256, 0 }, { 4 * p, 256, 0 }, { 16 * p, 256, 0 }, { 64 * p, 256, 0 },
      { 16 * p, 1, 0 }, { 16 * p, 16, 0 }, { 16 * p, 256, 1 },
    };
    int ncfg = (int)(sizeof cfg / sizeof *cfg);
    double base = 1e18, best[16], bph[16][3], bmx[16], bmb[16];
    int ok[16];
    for (int c = 0; c < ncfg; c++) {
      if (cfg[c].b > MAXB) cfg[c].b = MAXB;
      best[c] = 1e18;
      ok[c] = 1;
    }
    for (int r = 0; r < ROUNDS; r++) {
      memcpy(inp, src, NELEM * sizeof *inp);
      memcpy(tmp, src, NELEM * sizeof *tmp);
      double t0 = now();
      msort(inp, tmp, 0, NELEM);
      double t = now() - t0;
      if (t < base) base = t;
      for (int c = 0; c < ncfg; c++) {
        double ph[3], mx;
        t = run(p, cfg[c].b, cfg[c].over, cfg[c].range, ph, &mx);
        if (!same_as_ref()) ok[c] = 0;
        if (t < best[c]) {
          best[c] = t;
          memcpy(bph[c], ph, sizeof ph);
          bmx[c] = mx;
          bmb[c] = maxbuck();
        }
      }
    }
    printf("dist=%s n=%ld serial=%.4f\n", dist ? "skew" : "uni", (long)NELEM, base);
    for (int c = 0; c < ncfg; c++)
      printf("p=%d pivots=%s b=%d o=%d t=%.4f speedup=%.2f same=%d maxbuck=%.2f"
             " count=%.4f scatter=%.4f sort=%.4f bigbucket=%.4f depth=%.4f\n",
             p, cfg[c].range ? "range" : "sample", cfg[c].b, cfg[c].over, best[c],
             base / best[c], ok[c], bmb[c], bph[c][0], bph[c][1], bph[c][2], bmx[c],
             bmx[c] + 1e-9);
  }
  return 0;
}
