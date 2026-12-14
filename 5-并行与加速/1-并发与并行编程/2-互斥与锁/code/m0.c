/* 第 0 步：把竞态造出来。n 条线程各对同一个计数器加一 iters 次，数一数丢了多少次更新。
   用法：./m0 <线程数> <每条线程的次数> */
#include "bench.h"

static volatile long cnt;                      /* volatile 迫使每次自增都真的访问内存 */
static long iters = 1000000;
static int nth = 4;
static pthread_barrier_t gate;

static void *bump(void *a) {
  pin((int)(long)a);
  pthread_barrier_wait(&gate);
  for (long i = 0; i < iters; i++)
    cnt++;                                     /* 读、改、写三条指令，不是一条 */
  return NULL;
}

int main(int argc, char **argv) {
  if (argc > 1) nth = atoi(argv[1]);
  if (argc > 2) iters = atol(argv[2]);
  pthread_t t[MAXT];
  pthread_barrier_init(&gate, NULL, nth);
  for (long i = 0; i < nth; i++) pthread_create(&t[i], NULL, bump, (void *)i);
  for (int i = 0; i < nth; i++) pthread_join(t[i], NULL);
  long want = (long)nth * iters;
  printf("nth=%d want=%ld got=%ld lost=%ld lost_frac=%.3f\n",
         nth, want, cnt, want - cnt, (double)(want - cnt) / (double)want);
  return 0;
}
