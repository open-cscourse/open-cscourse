/* 第 3 步：派生汇合。用递归分治表达任务，派生右半、自己做左半，到汇合点时
   自己那一半若已被偷走就边等边干别的活。扫粒度阈值，看开销与负载不均的权衡。
   用法：./t3 [线程数]  */
#include "task.h"

#define MAXQ 4096

typedef struct Spawn {
  long lo, hi;                                 /* 跨单元的那一类任务：单元区间 */
  double a, b, fa, fm, fb, whole;              /* 单元之内的那一类任务：子区间 */
  int dep, wide;
  double res;
  _Atomic int done;
} Spawn;

typedef struct {
  _Alignas(64) atomic_flag lk;
  long head, tail;
  Spawn *q[MAXQ];
  int id, cpu;
  long spawned, stole;
  double busy;
} Worker;

static Worker wk[8];
static int nw;
static double grain;                           /* 粒度阈值，单位是单元 */
static _Atomic int stop;

static void lock(Worker *w) { while (atomic_flag_test_and_set(&w->lk)) continue; }
static void unlock(Worker *w) { atomic_flag_clear(&w->lk); }

static void push(Worker *w, Spawn *s) {        /* 派生：放进自己队列的队尾 */
  lock(w);
  if (w->tail >= MAXQ) abort();
  w->q[w->tail++] = s;
  unlock(w);
  w->spawned++;
}

static int pop_if(Worker *w, Spawn *s) {       /* 队尾正好是它才取回来，否则已被偷走 */
  int ok = 0;
  lock(w);
  if (w->tail > w->head && w->q[w->tail - 1] == s) { w->tail--; ok = 1; }
  unlock(w);
  return ok;
}

static Spawn *take(Worker *w, int head) {      /* head 为真时从队头取，这是偷；否则从队尾取 */
  Spawn *s = NULL;
  lock(w);
  if (w->tail > w->head) s = head ? w->q[w->head++] : w->q[--w->tail];
  unlock(w);
  return s;
}

static double pwide(long lo, long hi, Worker *w);
static double pnarrow(double a, double b, double fa, double fm, double fb, double whole,
                      int dep, Worker *w);

static void execute(Spawn *s, Worker *w) {
  s->res = s->wide ? pwide(s->lo, s->hi, w)
                   : pnarrow(s->a, s->b, s->fa, s->fm, s->fb, s->whole, s->dep, w);
  atomic_store(&s->done, 1);
}

/* 等汇合的时候不闲着：先取自己队列里的活，没有就随机挑一个受害者去偷 */
static void help(Worker *w) {
  Spawn *s = take(w, 0);
  if (!s) {
    uint64_t seed = mix((uint64_t)w->id * 0x9E37 + (uint64_t)w->spawned + 1);
    for (int k = 0; k < nw && !s; k++) {
      int v = (int)((seed + (uint64_t)k) % (uint64_t)nw);
      if (v != w->id) s = take(&wk[v], 1);
    }
    if (s) w->stole++;
  }
  if (s) execute(s, w);
  else sched_yield();
}

static double join(Spawn *s, Worker *w) {      /* 汇合点：自己拿回来做，或者边等边干别的 */
  if (pop_if(w, s)) execute(s, w);
  else while (!atomic_load(&s->done)) help(w);
  return s->res;
}

static double pwide(long lo, long hi, Worker *w) {
  if (hi - lo == 1) {                          /* 落到一个单元上，改按子区间递归 */
    double a = (double)lo, b = a + 1.0, fa = f(a), fm = f(a + 0.5), fb = f(b);
    tl_evals += 3;
    return pnarrow(a, b, fa, fm, fb, simp(a, b, fa, fm, fb), MAXDEP, w);
  }
  long mid = (lo + hi) / 2;
  if ((double)(hi - lo) <= grain) {            /* 阈值以下不再派生，整段自己做完 */
    double l = pwide(lo, mid, w);
    return l + pwide(mid, hi, w);
  }
  Spawn s = { .lo = mid, .hi = hi, .wide = 1, .done = 0 };
  push(w, &s);                                 /* 派生右半 */
  double l = pwide(lo, mid, w);                /* 自己做左半 */
  return l + join(&s, w);
}

static double pnarrow(double a, double b, double fa, double fm, double fb, double whole,
                      int dep, Worker *w) {
  if (b - a <= grain) return adapt(a, b, fa, fm, fb, whole, dep);
  double m = 0.5 * (a + b), lm = 0.5 * (a + m), rm = 0.5 * (m + b);
  double flm = f(lm), frm = f(rm);
  double L = simp(a, m, fa, flm, fm), R = simp(m, b, fm, frm, fb);
  tl_evals += 2;
  if (dep <= 0 || fabs(L + R - whole) <= TOL) return L + R + (L + R - whole) / 15.0;
  Spawn s = { .a = m, .b = b, .fa = fm, .fm = frm, .fb = fb, .whole = R, .dep = dep - 1,
              .wide = 0, .done = 0 };
  push(w, &s);
  double l = pnarrow(a, m, fa, flm, fm, L, dep - 1, w);
  return l + join(&s, w);
}

static void *spin(void *a) {                   /* 后台工作线程：没活就偷，没得偷就让出处理器 */
  Worker *w = a;
  pin(w->cpu);
  double t0 = now();
  while (!atomic_load(&stop)) help(w);
  w->busy = now() - t0;
  return NULL;
}

static double run(int n, double g, double *out) {
  pthread_t th[8];
  nw = n;
  grain = g;
  atomic_store(&stop, 0);
  for (int i = 0; i < n; i++) {
    wk[i] = (Worker){ .head = 0, .tail = 0, .id = i, .cpu = i };
    atomic_flag_clear(&wk[i].lk);
  }
  for (int i = 1; i < n; i++) pthread_create(&th[i], NULL, spin, &wk[i]);
  pin(0);
  double t0 = now();
  *out = pwide(0, NCELL, &wk[0]);
  double t = now() - t0;
  atomic_store(&stop, 1);
  for (int i = 1; i < n; i++) pthread_join(th[i], NULL);
  return t;
}

int main(int argc, char **argv) {
  int n = argc > 1 ? atoi(argv[1]) : 2;
  double gs[] = { 256, 64, 8, 1, 0.125, 0.0078125, 4.8828125e-4, 3.0517578125e-5,
                  1.9073486328125e-6 };
  int ng = (int)(sizeof gs / sizeof *gs);
  double base = 1e18, best[16], val[16], ref = 0;
  long sp[16], st[16];
  for (int k = 0; k < ng; k++) best[k] = 1e18;
  for (int round = 0; round < ROUNDS; round++) {
    double r[NCELL], t0 = now();
    for (long i = 0; i < NCELL; i++) r[i] = cell(i);
    double t = now() - t0;
    if (t < base) { base = t; ref = treesum(r, 0, NCELL); }
    for (int k = 0; k < ng; k++) {
      double out;
      t = run(n, gs[k], &out);
      if (t < best[k]) {
        best[k] = t;
        val[k] = out;
        sp[k] = st[k] = 0;
        for (int i = 0; i < n; i++) { sp[k] += wk[i].spawned; st[k] += wk[i].stole; }
      }
    }
  }
  printf("p=%d base=%.4f sum=%.12f\n", n, base, ref);
  for (int k = 0; k < ng; k++)
    printf("grain=%.8g t=%.4f speedup=%.2f same=%d tasks=%ld steals=%ld us/task=%.3f\n",
           gs[k], best[k], base / best[k], val[k] == ref, sp[k], st[k],
           1e6 * base / (double)(sp[k] + 1));
  return 0;
}
