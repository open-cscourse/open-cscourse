// 在真实机器上运行 SB（store buffering）石蕊测试。用法：./sb > sb.csv
// 两个线程固定在不同的核上。每一轮，线程 0 执行 x = 1; r1 = y;，线程 1 执行 y = 1; r2 = x;，
// 其中 x 和 y 一开始都是 0。如果两次读都得到 0，就说明某个写还没对对方可见，读就已经执行了。
// 同样的测试有三种写法，分别用宽松的原子操作、在中间加屏障，以及全部用顺序一致的原子操作。
#define _GNU_SOURCE
#include <pthread.h>
#include <sched.h>
#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

enum { ITER = 400000, TRIALS = 5, CPU_A = 0, CPU_B = 1 };      // CPU_A 和 CPU_B 要选在不同的核上

typedef struct { _Atomic int x; char pad[60]; _Atomic int y; char pad2[60]; } Cell;   // x 和 y 各占一个缓存块
typedef int (*Body)(_Atomic int *mine, _Atomic int *theirs);

// 下面三种写法都先把 1 写进自己的变量 mine，再读对方的变量 theirs，返回读到的值
static int relaxed(_Atomic int *mine, _Atomic int *theirs) {
  atomic_store_explicit(mine, 1, memory_order_relaxed);
  return atomic_load_explicit(theirs, memory_order_relaxed);
}
static int fenced(_Atomic int *mine, _Atomic int *theirs) {
  atomic_store_explicit(mine, 1, memory_order_relaxed);
  atomic_thread_fence(memory_order_seq_cst);                   // 屏障使写对所有核可见之后才执行后面的读
  return atomic_load_explicit(theirs, memory_order_relaxed);
}
static int seq_cst(_Atomic int *mine, _Atomic int *theirs) {
  atomic_store(mine, 1);                                       // 默认的内存序就是顺序一致
  return atomic_load(theirs);
}

static Cell *cells;                                            // 每一轮用一个新的 Cell，不用重新清零
static unsigned char *result[2];                               // 两个线程各自读到的值
static _Atomic int arrived;                                    // 用来让两个线程每一轮同时出发
typedef struct { int me, cpu; Body body; } Job;

static void *worker(void *arg) {
  Job *j = arg;
  cpu_set_t set;
  CPU_ZERO(&set);
  CPU_SET(j->cpu, &set);
  pthread_setaffinity_np(pthread_self(), sizeof set, &set);
  for (int i = 0; i < ITER; i++) {
    atomic_fetch_add(&arrived, 1);                             // 自旋屏障，两个线程都到了才开始这一轮
    while (atomic_load(&arrived) < 2 * (i + 1)) ;
    Cell *c = &cells[i];
    result[j->me][i] = (unsigned char)(j->me == 0 ? j->body(&c->x, &c->y) : j->body(&c->y, &c->x));
  }
  return NULL;
}

// 做一次完整的测试，返回两次读都得到 0 的轮数
static int trial(Body body) {
  memset(cells, 0, ITER * sizeof(Cell));
  atomic_store(&arrived, 0);
  Job a = { 0, CPU_A, body }, b = { 1, CPU_B, body };
  pthread_t ta, tb;
  pthread_create(&ta, NULL, worker, &a);
  pthread_create(&tb, NULL, worker, &b);
  pthread_join(ta, NULL);
  pthread_join(tb, NULL);
  int both_zero = 0;
  for (int i = 0; i < ITER; i++) both_zero += result[0][i] == 0 && result[1][i] == 0;
  return both_zero;
}

int main(void) {
  cells = aligned_alloc(64, ITER * sizeof(Cell));
  result[0] = malloc(ITER); result[1] = malloc(ITER);
  const char *name[] = { "relaxed", "fence", "seq_cst" };
  Body body[] = { relaxed, fenced, seq_cst };
  printf("variant,trial,iterations,both_zero\n");
  for (int v = 0; v < 3; v++)
    for (int t = 0; t < TRIALS; t++) {
      printf("%s,%d,%d,%d\n", name[v], t, ITER, trial(body[v]));
      fflush(stdout);
    }
  return 0;
}
