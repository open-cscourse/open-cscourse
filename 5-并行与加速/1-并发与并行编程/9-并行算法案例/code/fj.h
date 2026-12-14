/* 一个最小的派生汇合运行时，结构与 5.1.7 第 2、3 步相同：每条线程一个双端队列，
   主人在队尾推入和取出，小偷从队头取；汇合点上自己那一半若已被偷走，就边等边干别的活。
   各步自己给出 fj_body，它是一个子任务要做的事。*/
#ifndef FJ_H
#define FJ_H
#include "alg.h"

/* 一个派生出去的子任务：调用 body(lo, hi, w) 做掉 [lo, hi) 这一段。*/
typedef struct Spawn {
  long lo, hi;
  void *aux;
  _Atomic int done;
} Spawn;

typedef struct Worker {
  _Alignas(64) atomic_flag lk;
  long head, tail;
  Spawn *q[MAXQ];
  int id, cpu;
  long spawned, stole;
} Worker;

static Worker wk[MAXTHR];
static int nw;
static _Atomic int fj_stop;
static inline void fj_body(long lo, long hi, void *aux, Worker *w);   /* 由各步自己给出 */

static inline void fj_lock(Worker *w) { while (atomic_flag_test_and_set(&w->lk)) continue; }
static inline void fj_unlock(Worker *w) { atomic_flag_clear(&w->lk); }

static inline void fj_push(Worker *w, Spawn *s) {     /* 派生：放进自己队列的队尾 */
  fj_lock(w);
  if (w->tail >= MAXQ) abort();
  w->q[w->tail++] = s;
  fj_unlock(w);
  w->spawned++;
}

static inline int fj_pop_if(Worker *w, Spawn *s) {    /* 队尾正好是它才取回来，否则已被偷走 */
  int ok = 0;
  fj_lock(w);
  if (w->tail > w->head && w->q[w->tail - 1] == s) { w->tail--; ok = 1; }
  fj_unlock(w);
  return ok;
}

static inline Spawn *fj_take(Worker *w, int head) {   /* head 为真时从队头取，这是偷 */
  Spawn *s = NULL;
  fj_lock(w);
  if (w->tail > w->head) s = head ? w->q[w->head++] : w->q[--w->tail];
  fj_unlock(w);
  return s;
}

static inline void fj_exec(Spawn *s, Worker *w) {
  fj_body(s->lo, s->hi, s->aux, w);
  atomic_store(&s->done, 1);
}

static inline void fj_help(Worker *w) {               /* 没活就从自己队列取，取不到就随机挑一个受害者 */
  Spawn *s = fj_take(w, 0);
  if (!s) {
    uint64_t seed = mix((uint64_t)w->id * 0x9E37 + (uint64_t)w->stole + 1);
    for (int k = 0; k < nw && !s; k++) {
      int v = (int)((seed + (uint64_t)k) % (uint64_t)nw);
      if (v != w->id) s = fj_take(&wk[v], 1);
    }
    if (s) w->stole++;
  }
  if (s) fj_exec(s, w);
  else sched_yield();
}

static inline void fj_join(Spawn *s, Worker *w) {     /* 汇合点：自己拿回来做，或者边等边干别的 */
  if (fj_pop_if(w, s)) fj_exec(s, w);
  else while (!atomic_load(&s->done)) fj_help(w);
}

static void *fj_spin(void *a) {                /* 后台工作线程：没活就偷，没得偷就让出处理器 */
  Worker *w = a;
  pin(w->cpu);
  while (!atomic_load(&fj_stop)) fj_help(w);
  return NULL;
}

static pthread_t fj_th[MAXTHR];

static inline void fj_start(int n) {                  /* 起 n−1 条后台线程，主线程是 0 号工作者 */
  nw = n;
  atomic_store(&fj_stop, 0);
  for (int i = 0; i < n; i++) {
    wk[i] = (Worker){ .head = 0, .tail = 0, .id = i, .cpu = i };
    atomic_flag_clear(&wk[i].lk);
  }
  for (int i = 1; i < n; i++) pthread_create(&fj_th[i], NULL, fj_spin, &wk[i]);
  pin(0);
}

static inline void fj_finish(void) {
  atomic_store(&fj_stop, 1);
  for (int i = 1; i < nw; i++) pthread_join(fj_th[i], NULL);
}

static inline long fj_steals(void) {
  long s = 0;
  for (int i = 0; i < nw; i++) s += wk[i].stole;
  return s;
}

static inline long fj_spawns(void) {
  long s = 0;
  for (int i = 0; i < nw; i++) s += wk[i].spawned;
  return s;
}

#endif
