/* 第 2 步：用协作式调度器让几条执行流轮流推进，再看一条不让出时会发生什么。
   用法：t2 rr | trace | hog */
#include "common.h"
#include "co.h"

enum { NCO = 3, STEPS = 200000 };
static long count[NCO];
static char trace[64];
static int tlen;
static long polite_moved, rude_moved;        /* 两个阶段里别人各推进了多少 */
static long limit = STEPS;
static int stop;

static void worker(void *a) {                /* 普通的执行流：干一点活，让一次，如此反复 */
  long me = (long)a;
  for (long i = 0; i < limit && !stop; i++) {
    count[me]++;
    if (tlen < (int)sizeof trace - 1) trace[tlen++] = (char)('A' + me);
    co_yield();
  }
  co_exit();
}

static long others(void) {
  long s = 0;
  for (int k = 0; k < NCO - 1; k++) s += count[k];
  return s;
}

static void hog(void *a) {                   /* 同一条执行流，先守规矩再不守规矩 */
  (void)a;
  long base = others();
  double t = now();
  while (now() - t < 0.3) co_yield();        /* 前 300 毫秒：每看一次表就让出一次 */
  polite_moved = others() - base;
  base = others();
  t = now();
  while (now() - t < 0.3) { }                /* 后 300 毫秒：一次也不让出 */
  rude_moved = others() - base;
  stop = 1;                                  /* 让另外两条也收工，整个程序才停得下来 */
  co_exit();
}

int main(int argc, char **argv) {
  const char *mode = argc > 1 ? argv[1] : "rr";
  pin(0);
  if (!strcmp(mode, "rr") || !strcmp(mode, "trace")) {
    double t0 = now();
    for (long k = 0; k < NCO; k++) co_create(worker, (void *)k);
    co_run();
    double el = now() - t0;
    long total = 0;
    for (int k = 0; k < NCO; k++) total += count[k];
    if (!strcmp(mode, "trace")) {
      trace[12] = 0;
      printf("mode=trace order=%s\n", trace);
    } else
      printf("mode=rr flows=%d switches=%ld total=%ld c0=%ld c1=%ld c2=%ld ns_per_switch=%.1f\n",
             NCO, co_switches, total, count[0], count[1], count[2], el / co_switches * 1e9);
  } else if (!strcmp(mode, "hog")) {
    limit = 1L << 60;                        /* 两条工作执行流一直跑到 hog 叫停为止 */
    for (long k = 0; k < NCO - 1; k++) co_create(worker, (void *)k);
    co_create(hog, NULL);
    co_run();
    printf("mode=hog polite_300ms=%ld rude_300ms=%ld\n", polite_moved, rude_moved);
  } else return 1;
  return 0;
}
