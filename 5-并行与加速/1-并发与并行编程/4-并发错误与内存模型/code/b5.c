/* 第 5 步：语言这一层的内存模型。三件事各测一遍。
   用法：b5 <sb|plain|barrier|atomic|cost> <轮数>
     sb       两条线程各写一个变量再各读另一个，数一数两边都读到旧值的轮数
     plain    发布方先写数据再举旗，等待方用普通变量等这面旗子
     vol      旗子加上 volatile
     barrier  普通变量，但循环里加一条编译器屏障
     atomic   旗子改成原子变量，举旗用释放语义、等待用获取语义
     cost     无争用时各种写法每次操作的纳秒数
   等待那几档仍然带看门狗，万一真的转不出来也不会挂住。 */
#include "bug.h"

typedef struct { _Atomic int x, y; char pad[64 - 2 * sizeof(int)]; } Cell;
static Cell *cell;
static long niter;
static unsigned char *res[2];            /* 每一轮两条线程各读到了什么 */
static _Atomic long arrived;
static double t0;
static const char *name;

/* 先把 1 写进自己的变量，再读对方的变量。两个操作都用宽松序，只保证各自原子。 */
static int relaxed_pair(_Atomic int *mine, _Atomic int *theirs) {
  atomic_store_explicit(mine, 1, memory_order_relaxed);
  return atomic_load_explicit(theirs, memory_order_relaxed);
}

static void *sb_thread(void *arg) {
  long me = (long)arg;
  for (long i = 0; i < niter; i++) {
    atomic_fetch_add(&arrived, 1);                   /* 两条线程对齐到同一轮再出发 */
    while (atomic_load(&arrived) < 2 * (i + 1)) continue;
    Cell *c = &cell[i];
    res[me][i] = (unsigned char)(me == 0 ? relaxed_pair(&c->x, &c->y)
                                         : relaxed_pair(&c->y, &c->x));
  }
  return NULL;
}

/* 发布方先把数据写好，再把旗子举起来；等待方看见旗子就去读数据。
   编译器看不见别的线程，普通变量的读因此可以提到循环外面只做一次。 */
static int data_plain, flag_plain;
static volatile int flag_vol;
static _Atomic int flag_atomic;

__attribute__((noinline)) static long wait_plain(void) {
  long n = 0;
  while (!flag_plain) n++;
  return n;
}
__attribute__((noinline)) static long wait_vol(void) {
  long n = 0;
  while (!flag_vol) n++;                             /* volatile 挡住了提取，但没有定序 */
  return n;
}
__attribute__((noinline)) static long wait_barrier(void) {
  long n = 0;
  while (!flag_plain) { n++; __asm__ volatile("" ::: "memory"); }   /* 优化屏障 */
  return n;
}
__attribute__((noinline)) static long wait_atomic(void) {
  long n = 0;
  while (!atomic_load_explicit(&flag_atomic, memory_order_acquire)) n++;
  return n;
}

static long spun, got;
static void *waiter(void *arg) {
  (void)arg;
  spun = strcmp(name, "plain") == 0 ? wait_plain()
       : strcmp(name, "vol") == 0 ? wait_vol()
       : strcmp(name, "barrier") == 0 ? wait_barrier() : wait_atomic();
  got = data_plain;                                  /* 旗子立起来了，数据应当已经写好 */
  atomic_fetch_add(&progress, 1);
  return NULL;
}

/* 下面两对函数只用来看编译器生成什么，测试脚本比较它们的汇编。 */
int payload;
_Atomic int ready;
__attribute__((noinline)) void publish_relaxed(void) {
  payload = 1;
  atomic_store_explicit(&ready, 1, memory_order_relaxed);
  payload = 2;
}
__attribute__((noinline)) void publish_release(void) {
  payload = 1;
  atomic_store_explicit(&ready, 1, memory_order_release);
  payload = 2;
}
__attribute__((noinline)) void publish_seqcst(void) {
  payload = 1;
  atomic_store(&ready, 1);
  payload = 2;
}

static void report(int stuck) {
  printf("mode=%s stuck=%s spun=%ld got=%ld secs=%.3f\n", name, stuck ? "yes" : "no",
         spun, got, wall() - t0);
}

static volatile long counter;            /* 加 volatile 是为了让普通的读改写不被优化掉 */
static _Atomic long acounter;
static pthread_mutex_t lk = PTHREAD_MUTEX_INITIALIZER;

static void cost(void) {
  double a = wall();
  for (long i = 0; i < niter; i++) counter++;
  double b = wall();
  for (long i = 0; i < niter; i++)
    atomic_fetch_add_explicit(&acounter, 1, memory_order_relaxed);
  double c = wall();
  for (long i = 0; i < niter; i++) atomic_fetch_add(&acounter, 1);
  double d = wall();
  for (long i = 0; i < niter; i++) {
    pthread_mutex_lock(&lk);
    counter++;
    pthread_mutex_unlock(&lk);
  }
  double e = wall();
  printf("mode=cost iters=%ld plain=%.2fns relaxed=%.2fns seqcst=%.2fns mutex=%.2fns"
         " sum=%ld\n", niter, (b - a) / niter * 1e9, (c - b) / niter * 1e9,
         (d - c) / niter * 1e9, (e - d) / niter * 1e9, counter + atomic_load(&acounter));
}

int main(int argc, char **argv) {
  name = argc > 1 ? argv[1] : "sb";
  niter = argc > 2 ? atol(argv[2]) : 200000;
  t0 = wall();
  if (strcmp(name, "cost") == 0) { cost(); return 0; }
  if (strcmp(name, "sb") == 0) {
    pthread_t t[2];
    cell = calloc((size_t)niter, sizeof *cell);
    for (int i = 0; i < 2; i++) res[i] = calloc((size_t)niter, 1);
    for (long i = 0; i < 2; i++) pthread_create(&t[i], NULL, sb_thread, (void *)i);
    for (int i = 0; i < 2; i++) pthread_join(t[i], NULL);
    long both_zero = 0;
    for (long i = 0; i < niter; i++) both_zero += res[0][i] == 0 && res[1][i] == 0;
    printf("mode=sb iters=%ld both_zero=%ld rate=%.4f%% secs=%.2f\n", niter, both_zero,
           100.0 * both_zero / niter, wall() - t0);
    return 0;
  }
  pthread_t t;
  watch_start(1.5, report);
  pthread_create(&t, NULL, waiter, NULL);
  usleep(100000);
  data_plain = 42;                                   /* 先写数据 */
  flag_plain = flag_vol = 1;                         /* 再举旗子 */
  atomic_store_explicit(&flag_atomic, 1, memory_order_release);
  pthread_join(t, NULL);
  watch_done();
  return 0;
}
