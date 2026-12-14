/* 第 1 步：只用普通的读和写能不能做到互斥。两条线程跑皮特森算法，数一数有多少次
   两条线程同时进了临界区。
   用法：./m1 fence <0|1|2> <轮数>   0 只有 volatile，1 加编译屏障，2 再加内存屏障
         ./m1 plain  <轮数>          共享变量不加 volatile，在子进程里跑，带超时 */
#include "bench.h"
#include <signal.h>
#include <sys/wait.h>

static volatile int flag[2], turn;             /* 举起的旗子，以及门上的字条 */
static volatile int occupant;                  /* 谁在临界区里，用来检出互斥被破坏 */
static long rounds = 2000000;
static long viol[2];
static int mode;

static void fence(void) {
  if (mode >= 1) __asm__ __volatile__("" ::: "memory");   /* 只拦住编译器 */
  if (mode >= 2) atomic_thread_fence(memory_order_seq_cst);/* 再拦住处理器 */
}

static void *peterson(void *a) {
  long me = (long)a, other = 1 - me;
  pin((int)me);
  for (long i = 0; i < rounds; i++) {
    flag[me] = 1;                              /* 举起自己的旗子 */
    fence();
    turn = (int)other;                         /* 把对方的名字贴在门上 */
    fence();
    while (flag[other] && turn == (int)other)  /* 对方不举旗，或者门上是自己的名字，就进去 */
      ;
    occupant = (int)me + 1;                    /* 临界区：检查这段时间里只有自己 */
    for (int k = 0; k < 16; k++) __builtin_ia32_pause();
    if (occupant != (int)me + 1) viol[me]++;
    flag[me] = 0;
  }
  return NULL;
}

static int plain_flag[2], plain_turn;          /* 同一套协议，但是不加 volatile */

static void *plain(void *a) {
  long me = (long)a, other = 1 - me;
  pin((int)me);
  for (long i = 0; i < rounds; i++) {
    plain_flag[me] = 1;
    plain_turn = (int)other;
    while (plain_flag[other] && plain_turn == (int)other)
      ;
    plain_flag[me] = 0;
  }
  return NULL;
}

static void run(void *(*fn)(void *)) {
  pthread_t t[2];
  for (long i = 0; i < 2; i++) pthread_create(&t[i], NULL, fn, (void *)i);
  for (int i = 0; i < 2; i++) pthread_join(t[i], NULL);
}

int main(int argc, char **argv) {
  const char *what = argc > 1 ? argv[1] : "fence";
  if (strcmp(what, "plain") == 0) {
    if (argc > 2) rounds = atol(argv[2]);
    pid_t p = fork();                          /* 这一版可能永远停不下来，隔离到子进程里 */
    if (p == 0) { run(plain); _exit(0); }
    for (int i = 0; i < 200; i++) {            /* 最多等两秒 */
      int st;
      if (waitpid(p, &st, WNOHANG) == p) { printf("plain finished=1\n"); return 0; }
      nap_us(10000);
    }
    kill(p, SIGKILL);
    waitpid(p, NULL, 0);
    printf("plain finished=0\n");               /* 卡住就是预期结果 */
    return 0;
  }
  if (argc > 2) mode = atoi(argv[2]);
  if (argc > 3) rounds = atol(argv[3]);
  run(peterson);
  printf("mode=%d rounds=%ld viol=%ld\n", mode, rounds, viol[0] + viol[1]);
  return 0;
}
