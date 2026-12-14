/* 第 3 步：五点模板的若干轮雅可比迭代。一轮之内各个格点互不依赖，轮与轮之间全是依赖，
   所以并行度在轮内、同步点在轮间。朴素版每轮把整张网格搬一遍，分块版一次做 R 轮，
   让一块数据在缓存里待着被用 R 次，代价是重算一圈外沿。用法：./s3 [线程数]  */
#include "alg.h"

#define N 4096                                 /* 网格边长，一张网格 64 MiB */
#define NSTEP 16                               /* 总共迭代多少轮 */
#define LWMAX 192                              /* 局部缓冲区的最大边长 */
#define ROUNDS 3

static int TW = 128;                           /* 分块的边长 */
static int RR = 4;                             /* 一块连做多少轮 */
static int LW;                                 /* 局部缓冲区的边长，即 TW + 2·RR */

static float *ga, *gb, *gref;
static int nthr;
static _Atomic long next_tile;
static _Atomic long updates;
static long ntx;

/* 五点模板的一个格点：自己与上下左右五个值的平均。一轮里所有格点都只读上一轮的值，
   所以轮内没有任何依赖，谁先算谁后算都一样。*/
static inline float five(const float *a, long i, long j, long w) {
  return 0.2f * (a[i * w + j] + a[(i - 1) * w + j] + a[(i + 1) * w + j] + a[i * w + j - 1] +
                 a[i * w + j + 1]);
}

static void *sweep(void *v) {                  /* 朴素版的一轮：每条线程包下一条行带 */
  Seg *s = v;
  pin(s->cpu);
  long lo = 1 + (N - 2) * s->id / nthr, hi = 1 + (N - 2) * (s->id + 1) / nthr;
  for (long i = lo; i < hi; i++)
    for (long j = 1; j < N - 1; j++) gb[i * N + j] = five(ga, i, j, N);
  return NULL;
}

/* 分块版的一块：把这一块连同外面 RR 圈一起拷进局部缓冲区，就地做 RR 轮，每轮能算对的范围
   向内收一圈，RR 轮之后正中间的 TW×TW 正好全对，把它写回去。*/
static void tile(long ti, long tj, float *lu, float *lv) {
  long i0 = 1 + ti * TW, j0 = 1 + tj * TW;
  long ih = i0 + TW - 1 < N - 2 ? i0 + TW - 1 : N - 2;
  long jh = j0 + TW - 1 < N - 2 ? j0 + TW - 1 : N - 2;
  long a0 = i0 - RR > 0 ? i0 - RR : 0, a1 = ih + RR < N - 1 ? ih + RR : N - 1;
  long b0 = j0 - RR > 0 ? j0 - RR : 0, b1 = jh + RR < N - 1 ? jh + RR : N - 1;
  long lh = a1 - a0 + 1, lw = b1 - b0 + 1;
  for (long i = 0; i < lh; i++) memcpy(lu + i * LW, ga + (a0 + i) * N + b0, (size_t)lw * 4);
  memcpy(lv, lu, (size_t)lh * LW * 4);         /* 两个缓冲区都装一份，外沿此后不再写 */
  long cnt = 0;
  for (int r = 0; r < RR; r++) {
    long p0 = i0 - (RR - r - 1), p1 = ih + (RR - r - 1);
    long q0 = j0 - (RR - r - 1), q1 = jh + (RR - r - 1);
    if (p0 < 1) p0 = 1;
    if (q0 < 1) q0 = 1;
    if (p1 > N - 2) p1 = N - 2;
    if (q1 > N - 2) q1 = N - 2;
    for (long i = p0; i <= p1; i++)
      for (long j = q0; j <= q1; j++) lv[(i - a0) * LW + (j - b0)] = five(lu, i - a0, j - b0, LW);
    cnt += (p1 - p0 + 1) * (q1 - q0 + 1);
    float *t = lu;
    lu = lv;
    lv = t;
  }
  for (long i = i0; i <= ih; i++)
    memcpy(gb + i * N + j0, lu + (i - a0) * LW + (j0 - b0), (size_t)(jh - j0 + 1) * 4);
  atomic_fetch_add(&updates, cnt);
}

static void *tiler(void *v) {                  /* 领一块算一块，块之间互不依赖 */
  Seg *s = v;
  pin(s->cpu);
  float *lu = aligned_alloc(64, (size_t)LWMAX * LWMAX * 4);
  float *lv = aligned_alloc(64, (size_t)LWMAX * LWMAX * 4);
  if (!lu || !lv) abort();
  for (;;) {
    long k = atomic_fetch_add(&next_tile, 1);
    if (k >= ntx * ntx) break;
    tile(k / ntx, k % ntx, lu, lv);
  }
  free(lu);
  free(lv);
  return NULL;
}

static void init(void) {
  for (long i = 0; i < N; i++)
    for (long j = 0; j < N; j++)
      ga[i * N + j] = (float)((double)(mix((uint64_t)(i * N + j)) % 1024) / 1024.0);
  memcpy(gb, ga, (size_t)N * N * 4);
}

static double run(int p, int blocked) {
  init();
  nthr = p;
  Seg arg[MAXTHR];
  for (int i = 0; i < p; i++) arg[i] = (Seg){ i, i, 0, NULL };
  atomic_store(&updates, 0);
  double t0 = now();
  for (int t = 0; t < NSTEP; t += blocked ? RR : 1) {
    if (blocked) {
      atomic_store(&next_tile, 0);
      para(p, tiler, arg);
    } else {
      para(p, sweep, arg);
    }
    float *q = ga;
    ga = gb;
    gb = q;
  }
  return now() - t0;
}

int main(int argc, char **argv) {
  int p = argc > 1 ? atoi(argv[1]) : 2;
  if (argc > 2) TW = atoi(argv[2]);
  if (argc > 3) RR = atoi(argv[3]);
  LW = TW + 2 * RR;
  if (LW > LWMAX || NSTEP % RR) return 2;
  ga = aligned_alloc(64, (size_t)N * N * 4);
  gb = aligned_alloc(64, (size_t)N * N * 4);
  gref = malloc((size_t)N * N * 4);
  if (!ga || !gb || !gref) return 1;
  ntx = (N - 2 + TW - 1) / TW;
  double base[2] = { 1e18, 1e18 }, best[2] = { 1e18, 1e18 };
  long up[2] = { 0, 0 };
  int same[2] = { 1, 1 };
  for (int r = 0; r < ROUNDS; r++)
    for (int blocked = 0; blocked < 2; blocked++) {
      double t = run(1, blocked);
      if (t < base[blocked]) base[blocked] = t;
      if (r == 0 && blocked == 0) memcpy(gref, ga, (size_t)N * N * 4);
      else if (memcmp(gref, ga, (size_t)N * N * 4) != 0) same[blocked] = 0;
      t = run(p, blocked);
      if (memcmp(gref, ga, (size_t)N * N * 4) != 0) same[blocked] = 0;
      if (t < best[blocked]) { best[blocked] = t; up[blocked] = atomic_load(&updates); }
    }
  long cells = (long)(N - 2) * (N - 2) * NSTEP;
  printf("n=%d steps=%d tile=%d rr=%d cells=%ld\n", N, NSTEP, TW, RR, cells);
  for (int blocked = 0; blocked < 2; blocked++)
    printf("kind=%s serial=%.4f ns/cell=%.3f gbytes=%.2f p=%d t=%.4f speedup=%.2f"
           " vs_naive=%.2f same=%d extra=%.3f barriers=%d\n",
           blocked ? "block" : "naive", base[blocked], 1e9 * base[blocked] / (double)cells,
           8e-9 * (double)cells / base[blocked], p, best[blocked],
           base[blocked] / best[blocked], base[0] / best[blocked], same[blocked],
           blocked ? (double)up[blocked] / (double)cells : 1.0,
           blocked ? NSTEP / RR : NSTEP);
  return 0;
}
