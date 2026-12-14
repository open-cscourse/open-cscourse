/* 第 2 步：各自一个双端队列，没活了去偷。自己从队尾取，偷别人时从队头取。
   量负载均衡、偷的次数，以及取一次任务的开销比共享队列低多少。用法：./t2  */
#include "task.h"

#define MAXQ 1024

typedef struct { long lo, hi; } Task;

typedef struct {
  _Alignas(64) atomic_flag lk;                 /* 每个队列一把自旋锁，各占一条缓存行 */
  long head, tail;                             /* 队列里是 q[head] 到 q[tail-1] */
  Task q[MAXQ];
  int cpu;
  long got, stole;                             /* 自己取到的任务数、偷到的任务数 */
  double busy;
} Deque;

static Deque dq[8];
static double r[NCELL];
static int nw;
static _Atomic int live;                       /* 还在干活的线程数，降到零就都退出 */

static void lock(Deque *d) { while (atomic_flag_test_and_set(&d->lk)) continue; }
static void unlock(Deque *d) { atomic_flag_clear(&d->lk); }

static int pop_tail(Deque *d, Task *out) {     /* 自己从队尾取，后进先出 */
  int ok = 0;
  lock(d);
  if (d->tail > d->head) { *out = d->q[--d->tail]; ok = 1; }
  unlock(d);
  return ok;
}

static int steal_head(Deque *d, Task *out) {   /* 小偷从队头取，拿的是最早入队的那个 */
  int ok = 0;
  lock(d);
  if (d->tail > d->head) { *out = d->q[d->head++]; ok = 1; }
  unlock(d);
  return ok;
}

static void *worker(void *a) {
  Deque *me = a;
  pin(me->cpu);
  uint64_t seed = (uint64_t)(me - dq) + 1;
  double t0 = now();
  for (;;) {
    Task t;
    if (pop_tail(me, &t)) {
      me->got++;
    } else {                                   /* 自己没活了，随机挑一个受害者去偷 */
      atomic_fetch_sub(&live, 1);
      int found = 0;
      while (atomic_load(&live) > 0) {
        seed = mix(seed);
        int v = (int)(seed % (uint64_t)nw);
        if (v != (int)(me - dq) && steal_head(&dq[v], &t)) { found = 1; break; }
      }
      if (!found) break;
      atomic_fetch_add(&live, 1);
      me->stole++;
    }
    for (long i = t.lo; i < t.hi; i++) r[i] = cell(i);
  }
  me->busy = now() - t0;
  return NULL;
}

static double run(int n, int m) {
  pthread_t th[8];
  nw = n;
  atomic_store(&live, n);
  for (int i = 0; i < n; i++) {                /* 任务先按静态划分放进各自的队列 */
    dq[i] = (Deque){ .head = 0, .tail = 0, .cpu = i };
    atomic_flag_clear(&dq[i].lk);
    for (int k = m * i / n; k < m * (i + 1) / n; k++)
      dq[i].q[dq[i].tail++] = (Task){ (long)NCELL * k / m, (long)NCELL * (k + 1) / m };
  }
  double t0 = now();
  for (int i = 0; i < n; i++) pthread_create(&th[i], NULL, worker, &dq[i]);
  for (int i = 0; i < n; i++) pthread_join(th[i], NULL);
  return now() - t0;
}

/* 只在自己的队列上取任务、不做任务：队列各在各的缓存行里，锁不必在核间搬 */
#define POPS 500000L
static void *popper(void *a) {
  Deque *me = a;
  pin(me->cpu);
  for (long k = 0; k < POPS; k++) {
    Task t;
    me->q[me->tail++] = (Task){ 0, 0 };
    if (!pop_tail(me, &t)) abort();
  }
  return NULL;
}

static double pop_cost(int n) {
  pthread_t th[8];
  for (int i = 0; i < n; i++) {
    dq[i] = (Deque){ .head = 0, .tail = 0, .cpu = i };
    atomic_flag_clear(&dq[i].lk);
  }
  double t0 = now();
  for (int i = 0; i < n; i++) pthread_create(&th[i], NULL, popper, &dq[i]);
  for (int i = 0; i < n; i++) pthread_join(th[i], NULL);
  return 1e9 * (now() - t0) / (double)POPS;
}

int main(void) {
  int ps[] = { 2, 4 }, npp = 2;
  int ms[] = { 32, 512 }, nm = 2;
  double base = 1e18, best[2][2], sum[2][2];
  Deque keep[2][2][8];
  for (int j = 0; j < npp; j++) for (int k = 0; k < nm; k++) best[j][k] = 1e18;
  for (int round = 0; round < ROUNDS; round++) {
    double t0 = now();
    for (long i = 0; i < NCELL; i++) r[i] = cell(i);
    double t = now() - t0;
    if (t < base) base = t;
    for (int j = 0; j < npp; j++)
      for (int k = 0; k < nm; k++) {
        t = run(ps[j], ms[k]);
        if (t < best[j][k]) {
          best[j][k] = t;
          sum[j][k] = treesum(r, 0, NCELL);
          memcpy(keep[j][k], dq, sizeof dq);
        }
      }
  }
  printf("base=%.4f\n", base);
  for (int j = 0; j < npp; j++)
    for (int k = 0; k < nm; k++) {
      int n = ps[j];
      double mx = 0, tot = 0;
      long st = 0;
      for (int i = 0; i < n; i++) {
        tot += keep[j][k][i].busy;
        mx = fmax(mx, keep[j][k][i].busy);
        st += keep[j][k][i].stole;
      }
      printf("p=%d m=%d t=%.4f speedup=%.2f same=%d imbal=%.2f steals=%ld", n, ms[k],
             best[j][k], base / best[j][k], sum[j][k] == sum[0][0], mx * n / tot, st);
      for (int i = 0; i < n; i++)
        printf(" got%d=%ld stole%d=%ld", i, keep[j][k][i].got, i, keep[j][k][i].stole);
      printf("\n");
    }
  for (int i = 0; i < 3; i++) {
    int n = (int[]){ 1, 2, 4 }[i];
    printf("pop p=%d ns=%.1f\n", n, pop_cost(n));
  }
  return 0;
}
