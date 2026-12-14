/* 第 3 步：不预防而是检测。每次取锁之前先把这条边记进图里，成环就报告。
   用法：b3 <wait|order|recover> <每线程转账次数>
     wait    维护等待图：谁阻塞在谁手里的锁上。环只在死锁真的形成时才闭合
     order   维护锁序图：只要某条线程持有 a 又去要 b 就记下 a→b。成环说明将来可能死锁。
             这一档特意让两条线程先后运行，整场执行没有并发，也就不可能死锁
     recover 用等待图检测，发现环的那条线程放掉自己手里的锁退回去重来
   程序被设计成会死锁，所以仍然带看门狗，由它兜底。 */
#include "bug.h"

enum { NT = 2 };                         /* 线程数 */
enum Mode { WAIT, ORDER, RECOVER };
static int mode;
static long nmove;
static Acc acc[NACC];
static pthread_mutex_t tlk = PTHREAD_MUTEX_INITIALIZER;  /* 保护下面这张图 */
static int owner[NACC];                  /* 每把锁此刻在哪条线程手里，-1 表示空闲 */
static int waitfor[NT];                  /* 每条线程此刻阻塞在哪把锁上，-1 表示没有 */
static int held[NT];                     /* 每条线程此刻持有的那把锁，-1 表示没有 */
static int edge[NACC][NACC];             /* 锁序图：持有行号那把锁时又去要列号那把 */
static long found_at = -1;               /* 第一次报出环是在第几轮 */
static char cycle[64];
static _Atomic long recovered;
static double t0;
static const char *name;

static void report(int stuck) {
  printf("mode=%s rounds=%ld stuck=%s cycle=%s at=%ld recovered=%ld secs=%.3f\n",
         name, atomic_load(&progress), stuck ? "yes" : "no",
         found_at < 0 ? "none" : cycle, found_at, atomic_load(&recovered), wall() - t0);
}

/* 锁序图里从 a 出发能不能走到 b。图只有 NACC 个结点，直接做深度优先搜索。 */
static int reaches(int a, int b, int *seen) {
  if (a == b) return 1;
  seen[a] = 1;
  for (int c = 0; c < NACC; c++)
    if (edge[a][c] && !seen[c] && reaches(c, b, seen)) return 1;
  return 0;
}

/* 等待图里从 me 出发沿“等谁—谁又等谁”走一圈，走回自己就是循环等待。 */
static int in_cycle(int me) {
  int at = me;
  for (int step = 0; step < NT; step++) {
    int lk = waitfor[at];
    if (lk < 0 || owner[lk] < 0) return 0;           /* 链断了，此刻没有循环等待 */
    at = owner[lk];
    if (at == me) return 1;
  }
  return 0;
}

/* 取一把锁，并在取之前先把这条边记进图里。返回 0 表示取到了，返回 -1 表示
   recover 模式下发现了环，调用者应当放掉手里的锁重来。 */
static int acquire(int me, int lk) {
  pthread_mutex_lock(&tlk);
  if (mode == ORDER && held[me] >= 0 && !edge[held[me]][lk]) {
    int seen[NACC] = { 0 };
    edge[held[me]][lk] = 1;                          /* 新加一条 a→b */
    if (reaches(lk, held[me], seen) && found_at < 0) {
      found_at = atomic_load(&progress);
      snprintf(cycle, sizeof cycle, "lock%d->lock%d->lock%d", held[me], lk, held[me]);
    }
  }
  waitfor[me] = lk;
  if (mode != ORDER && in_cycle(me)) {               /* 环闭合，死锁此刻已经形成 */
    if (found_at < 0) {
      found_at = atomic_load(&progress);
      snprintf(cycle, sizeof cycle, "T%d(lock%d)->T%d(lock%d)->T%d", me, lk,
               owner[lk], waitfor[owner[lk]], me);
    }
    if (mode == WAIT) {
      waitfor[me] = -1;
      pthread_mutex_unlock(&tlk);
      if (!atomic_exchange(&reported, 1)) report(1);
      fflush(stdout);
      _exit(0);
    }
    waitfor[me] = -1;
    pthread_mutex_unlock(&tlk);
    atomic_fetch_add(&recovered, 1);
    return -1;
  }
  pthread_mutex_unlock(&tlk);
  pthread_mutex_lock(&acc[lk].lk);                   /* 到这里才真的去等这把锁 */
  pthread_mutex_lock(&tlk);
  waitfor[me] = -1;
  owner[lk] = me;
  held[me] = lk;
  pthread_mutex_unlock(&tlk);
  return 0;
}

static void release(int me, int lk) {
  pthread_mutex_lock(&tlk);
  owner[lk] = -1;
  if (held[me] == lk) held[me] = -1;
  pthread_mutex_unlock(&tlk);
  pthread_mutex_unlock(&acc[lk].lk);
}

static void *mover(void *arg) {
  int me = (int)(long)arg;
  int from = me % 2, to = 1 - from;
  for (long k = 0; k < nmove; k++) {
    while (acquire(me, from) < 0) sched_yield();
    if (acquire(me, to) < 0) {                       /* 第二把成了环，放掉第一把重来 */
      release(me, from);
      sched_yield();
      k--;
      continue;
    }
    acc[from].bal -= 1;
    acc[to].bal += 1;
    release(me, to);
    release(me, from);
    atomic_fetch_add(&progress, 1);
  }
  return NULL;
}

int main(int argc, char **argv) {
  name = argc > 1 ? argv[1] : "wait";
  nmove = argc > 2 ? atol(argv[2]) : 200000;
  const char *tab[] = { "wait", "order", "recover" };
  for (int i = 0; i < 3; i++) if (strcmp(name, tab[i]) == 0) mode = i;
  pthread_t t[NT];
  for (int i = 0; i < NACC; i++) {
    acc[i].bal = INIT;
    owner[i] = -1;
    pthread_mutex_init(&acc[i].lk, NULL);
  }
  for (int i = 0; i < NT; i++) waitfor[i] = held[i] = -1;
  t0 = wall();
  watch_start(1.5, report);
  if (mode == ORDER) {                   /* 一条跑完再跑下一条，这次执行里没有任何并发 */
    for (long i = 0; i < NT; i++) {
      pthread_create(&t[i], NULL, mover, (void *)i);
      pthread_join(t[i], NULL);
    }
  } else {
    for (long i = 0; i < NT; i++) pthread_create(&t[i], NULL, mover, (void *)i);
    for (int i = 0; i < NT; i++) pthread_join(t[i], NULL);
  }
  watch_done();
  return 0;
}
