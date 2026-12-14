/* 第 4 步：共享带来的代价。gap 模式让两条线程各自更新自己的那个计数器，谁也不读对方的，
   只改变两个计数器之间的距离；acc 模式把部分和分别放在线程自己的栈上、放在共享数组里
   相隔一个缓存行的两个元素上、放在共享数组里相邻的两个元素上，比较整个蒙特卡洛积分的时间。
   各种距离、各种写法都交错着测，机器上别的负载对它们影响相同。
   用法：./p4 gap|atomic|acc  */
#include "par.h"
#include <stdatomic.h>

#define SPAN 4096                              /* 放计数器的那块内存，远大于一个缓存行 */
#define NGAP 5

static long iters = 20000000L;
static char *area;                             /* 两个计数器都落在这块内存里 */
static const long gaps[NGAP] = { 8, 16, 32, 64, 128 };

typedef struct { long lo, hi; void *p; int cpu; } Arg;

static void *bump(void *a) {                   /* 普通的读改写：读出来加一再写回去 */
  Arg *g = a;
  pin(g->cpu);
  volatile long *p = g->p;                     /* volatile 保证每一次自增都真的访问内存 */
  for (long i = 0; i < iters; i++) (*p)++;
  return NULL;
}

static void *bump_atomic(void *a) {            /* 原子的读改写，它必须独占缓存行，见 5.1.2 */
  Arg *g = a;
  pin(g->cpu);
  _Atomic long *p = g->p;
  for (long i = 0; i < iters; i++) atomic_fetch_add_explicit(p, 1, memory_order_relaxed);
  return NULL;
}

static void *tally(void *a) {                  /* 蒙特卡洛积分，每命中一次就更新一次计数器 */
  Arg *g = a;
  pin(g->cpu);
  volatile long *p = g->p;
  for (long j = g->lo; j < g->hi; j++) {
    double x = (double)(mix(2 * (uint64_t)j) >> 11) * 0x1p-53;
    double y = (double)(mix(2 * (uint64_t)j + 1) >> 11) * 0x1p-53;
    if (x * x + y * y < 1.0) (*p)++;
  }
  return NULL;
}

static void *tally_local(void *a) {            /* 同一件事，但累加在自己栈上的局部变量里 */
  Arg *g = a;
  pin(g->cpu);
  long c = 0;
  for (long j = g->lo; j < g->hi; j++) {
    double x = (double)(mix(2 * (uint64_t)j) >> 11) * 0x1p-53;
    double y = (double)(mix(2 * (uint64_t)j + 1) >> 11) * 0x1p-53;
    if (x * x + y * y < 1.0) c++;
  }
  *(long *)g->p = c;                           /* 算完才写一次共享内存 */
  return NULL;
}

/* 两个计数器相距 gap 个字节，分别交给绑在两个物理核上的两条线程 */
static double race(void *(*fn)(void *), long gap, long n, long *sum) {
  pthread_t th[2];
  Arg arg[2] = { { 0, n / 2, area, 0 }, { n / 2, n, area + gap, 1 } };
  memset(area, 0, SPAN);
  double t0 = now();
  pthread_create(&th[0], NULL, fn, &arg[0]);
  pthread_create(&th[1], NULL, fn, &arg[1]);
  pthread_join(th[0], NULL);
  pthread_join(th[1], NULL);
  double t = now() - t0;
  *sum = *(long *)arg[0].p + *(long *)arg[1].p;
  return t;
}

int main(int argc, char **argv) {
  const char *mode = argc > 1 ? argv[1] : "gap";
  long sum = 0;
  double best[4] = { 1e18, 1e18, 1e18, 1e18 };
  if (posix_memalign((void **)&area, 128, SPAN)) return 1;
  if (!strcmp(mode, "acc")) {
    long n = NBASE / 5;                        /* 两千万个样本，四种写法算的是同一件事 */
    long h = 0;
    for (int r = 0; r < 5; r++) {
      double t0 = now();
      h = hits(0, n);                          /* 串行基准：一条线程，累加在局部变量里 */
      double t = now() - t0;
      if (t < best[0]) best[0] = t;
      t = race(tally_local, 64, n, &sum);      /* 两条线程，各自累加在局部变量里 */
      if (t < best[1]) best[1] = t;
      t = race(tally, 64, n, &sum);            /* 两个计数器相隔一个缓存行 */
      if (t < best[2]) best[2] = t;
      t = race(tally, 8, n, &sum);             /* 两个计数器挨在一起 */
      if (t < best[3]) best[3] = t;
    }
    printf("mode=acc n=%ld hits=%ld t1=%.4f\n", n, h, best[0]);
    const char *name[3] = { "local", "padded", "adjacent" };
    for (int i = 0; i < 3; i++)
      printf("acc=%s s=%.2f ns=%.2f\n", name[i], best[0] / best[i + 1],
             best[i + 1] * 1e9 / (double)n);
    printf("ratio=%.2f\n", best[3] / best[2]);
    return 0;
  }
  void *(*fn)(void *) = !strcmp(mode, "atomic") ? bump_atomic : bump;
  double bg[NGAP] = { 1e18, 1e18, 1e18, 1e18, 1e18 };
  for (int r = 0; r < 5; r++)
    for (int k = 0; k < NGAP; k++) {
      double t = race(fn, gaps[k], 2 * iters, &sum);
      if (t < bg[k]) bg[k] = t;
    }
  printf("mode=%s iters=%ld line=64\n", mode, iters);
  for (int k = 0; k < NGAP; k++)
    printf("gap=%ld ns=%.2f\n", gaps[k], bg[k] * 1e9 / (double)iters);
  printf("ratio=%.2f\n", bg[0] / bg[3]);
  return 0;
}
