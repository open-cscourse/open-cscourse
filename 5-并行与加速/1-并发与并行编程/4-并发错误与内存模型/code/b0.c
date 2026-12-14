/* 第 0 步：两个账户之间互相转账，谁也不加锁。一次转账由两个“读—改—写”组成，
   用法：b0 <线程数> <每线程转账次数> <试验次数> [log]
   最后数一数同样的输入跑这么多次，两个账户的余额之和出现过多少个不同的值。 */
#include "bug.h"

static Acc acc[NACC];
static int nthread, ntrial;
static long nmove;
static int logging;
static FILE *sink;

static void transfer(int from, int to, long amt) {   /* 没有任何同步的转账 */
  acc[from].bal -= amt;                              /* 读出余额、减、写回 */
  acc[to].bal += amt;                                /* 另一个账户同样是读改写 */
  if (logging) fprintf(sink, "%d %d %ld\n", from, to, amt);
}

static void *mover(void *arg) {
  long id = (long)arg;
  int from = (int)(id % 2), to = 1 - from;           /* 一半线程正着转，一半反着转 */
  for (long k = 0; k < nmove; k++) transfer(from, to, 1);
  return NULL;
}

static long trial(void) {
  pthread_t t[64];
  for (int i = 0; i < NACC; i++) acc[i].bal = INIT;
  for (long i = 0; i < nthread; i++) pthread_create(&t[i], NULL, mover, (void *)i);
  for (int i = 0; i < nthread; i++) pthread_join(t[i], NULL);
  long sum = 0;
  for (int i = 0; i < NACC; i++) sum += acc[i].bal;
  return sum;
}

int main(int argc, char **argv) {
  nthread = argc > 1 ? atoi(argv[1]) : 4;
  nmove = argc > 2 ? atol(argv[2]) : 20000;
  ntrial = argc > 3 ? atoi(argv[3]) : 100;
  logging = argc > 4 && strcmp(argv[4], "log") == 0;
  sink = fopen("/dev/null", "w");
  long want = (long)NACC * INIT, seen[4096];
  int nseen = 0, correct = 0;
  long lo = want, hi = want;
  double t0 = wall();
  for (int r = 0; r < ntrial; r++) {
    long sum = trial();
    if (sum == want) correct++;
    if (sum < lo) lo = sum;
    if (sum > hi) hi = sum;
    int found = 0;
    for (int i = 0; i < nseen; i++) found |= seen[i] == sum;
    if (!found && nseen < 4096) seen[nseen++] = sum;
  }
  printf("threads=%d moves=%ld trials=%d distinct=%d correct=%d low=%ld high=%ld"
         " worst=%.4f%% secs=%.2f\n", nthread, nmove, ntrial, nseen, correct,
         lo - want, hi - want,
         100.0 * (hi - lo) / ((double)nthread * nmove), wall() - t0);
  return 0;
}
