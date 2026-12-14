/* 第 4 步：活锁与饥饿。两者都不是“卡死”，线程一直在跑，只是不前进或者轮不到。
   用法：b4 <livelock|polite|starve> <尝试次数或秒数>
     livelock 两条线程各举一面旗子，看见对方举着就放下自己的再重来，谁也进不去
     polite   同样的规则，但谦让之后随机跳过几轮，对称一被打破就有人能走
     starve   四条线程抢一把测试置位自旋锁，数每条线程各拿到多少次 */
#include "bug.h"

enum { NSPIN = 4 };
static _Atomic int flag[2];              /* 两面旗子 */
static _Atomic long seq;                 /* 两条线程对齐用的会合计数 */
static _Atomic long yields;              /* 一共谦让了多少次 */
static long natt;
static int randomize;
static double t0;
static const char *name;

/* 两条线程在这里对齐：各自记着自己走过几次会合，两边都到了才一起往下走。
   有了它，“看见对方举着旗子”这件事每一轮都成立，活锁因此是确定的而不是碰运气。 */
static void meet(long *n) {
  (*n)++;
  atomic_fetch_add(&seq, 1);
  while (atomic_load(&seq) < 2 * *n) continue;
}

static void *polite(void *arg) {
  int me = (int)(long)arg, other = 1 - me;
  unsigned long s = 0x9e3779b9UL * (unsigned long)(me + 1);
  long n = 0, skip = 0;
  for (long a = 0; a < natt; a++) {
    meet(&n);
    if (skip > 0) skip--;                            /* 这一轮主动不举旗 */
    else atomic_store(&flag[me], 1);                 /* 举起自己的旗子 */
    meet(&n);
    int up = atomic_load(&flag[me]), theirs = atomic_load(&flag[other]);
    meet(&n);                                        /* 两边都看过了才动手 */
    if (up && !theirs) {
      atomic_fetch_add(&progress, 1);                /* 进去了，这才算一次进展 */
    } else if (up) {                                 /* 对方也举着，那我让一下 */
      atomic_fetch_add(&yields, 1);
      if (randomize) skip = (long)(xorshift(&s) % 4);
    }
    atomic_store(&flag[me], 0);
    meet(&n);
  }
  return NULL;
}

static atomic_flag spin = ATOMIC_FLAG_INIT;          /* 最简单的测试置位自旋锁 */
static _Atomic long serial;                          /* 这把锁一共被交出去多少次 */
static long got[NSPIN], gap[NSPIN], last[NSPIN];
static long hist[NSPIN][24];             /* 相邻两次拿到锁之间，锁被交给别人多少次 */
static _Atomic int stop;
static long sink;

static void *grabber(void *arg) {
  int me = (int)(long)arg;
  while (!atomic_load(&stop)) {
    while (atomic_flag_test_and_set_explicit(&spin, memory_order_acquire)) continue;
    long s = atomic_fetch_add(&serial, 1);
    long g = s - last[me] - 1;                        /* 这期间锁被交给别人多少次 */
    if (g > gap[me]) gap[me] = g;
    int b = 0;
    while (g >> b && b < 23) b++;                     /* 按 2 的幂分档 */
    hist[me][b]++;
    last[me] = s;
    got[me]++;
    for (int i = 0; i < 200; i++) sink += i;          /* 临界区里的一点正事 */
    atomic_flag_clear_explicit(&spin, memory_order_release);
  }
  return NULL;
}

static void report(int stuck) {
  if (strcmp(name, "starve") == 0) {
    long lo = got[0], hi = got[0], sum = 0, worst = 0;
    for (int i = 0; i < NSPIN; i++) {
      if (got[i] < lo) lo = got[i];
      if (got[i] > hi) hi = got[i];
      if (gap[i] > worst) worst = gap[i];
      sum += got[i];
    }
    printf("mode=starve total=%ld", sum);
    for (int i = 0; i < NSPIN; i++) printf(" T%d=%ld", i, got[i]);
    printf(" ratio=%.1f worstgap=%ld secs=%.2f\n", lo ? (double)hi / lo : 0.0, worst,
           wall() - t0);
    printf("gapdist");                                /* 等待档位的分布，各档合计 */
    for (int b = 0; b < 24; b++) {
      long c = 0;
      for (int i = 0; i < NSPIN; i++) c += hist[i][b];
      if (c) printf(" %d:%ld", b, c);
    }
    printf("\n");
  } else {
    printf("mode=%s progress=%ld yields=%ld stuck=%s secs=%.3f\n", name,
           atomic_load(&progress), atomic_load(&yields), stuck ? "yes" : "no",
           wall() - t0);
  }
}

int main(int argc, char **argv) {
  name = argc > 1 ? argv[1] : "livelock";
  natt = argc > 2 ? atol(argv[2]) : 200000;
  randomize = strcmp(name, "polite") == 0;
  t0 = wall();
  if (strcmp(name, "starve") == 0) {
    pthread_t t[NSPIN];
    for (int i = 0; i < NSPIN; i++) last[i] = -1;
    for (long i = 0; i < NSPIN; i++) pthread_create(&t[i], NULL, grabber, (void *)i);
    usleep((useconds_t)(natt * 1000));               /* 跑 natt 毫秒 */
    atomic_store(&stop, 1);
    for (int i = 0; i < NSPIN; i++) pthread_join(t[i], NULL);
    report(0);
    return 0;
  }
  pthread_t t[2];
  watch_start(1.5, report);                          /* 活锁也要由看门狗兜底 */
  for (long i = 0; i < 2; i++) pthread_create(&t[i], NULL, polite, (void *)i);
  for (int i = 0; i < 2; i++) pthread_join(t[i], NULL);
  watch_done();
  return 0;
}
