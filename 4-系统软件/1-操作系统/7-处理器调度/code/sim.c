/* 一个单处理器的调度模拟器。引擎与策略分开：这里只负责生成可复现的负载、
   推进时间、按同一套口径统计指标，挑谁跑由 pol.c 决定。
   用法：./sim <策略> <负载> [时间片纳秒] [切换开销纳秒]
   输出是一行 键=值，供 test.py 逐项核对。 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "sim.h"

Task T[MAXT];
int  NT;
long SWITCH_NS = 1600;                     /* 一次上下文切换 1.6 微秒，见 4.1.6 */
long QUANTUM   = 4000000;                  /* 默认时间片 4 毫秒 */
long now;
unsigned long rng_state = 20260101;
static int trace;

unsigned long rnd(void) {
  rng_state ^= rng_state << 13;
  rng_state ^= rng_state >> 7;
  rng_state ^= rng_state << 17;
  return rng_state;
}

long rnd_range(long lo, long hi) { return lo + (long)(rnd() % (unsigned long)(hi - lo + 1)); }

int is_ready(int i) { return T[i].st == READY; }

/* 一个只有一段计算的任务 */
static void add(long arrive, long cpu, int weight) {
  Task *t = &T[NT++];
  memset(t, 0, sizeof *t);
  t->arrive = arrive; t->nph = 1; t->cpu[0] = cpu; t->weight = weight;
}

/* 一个反复“算一小会儿、等一阵 I/O”的交互型任务 */
static void add_inter(long arrive, int n, long cpu, long io, int weight) {
  Task *t = &T[NT++];
  memset(t, 0, sizeof *t);
  t->arrive = arrive; t->nph = n; t->weight = weight; t->inter = 1;
  for (int k = 0; k < n; k++) { t->cpu[k] = cpu; t->io[k] = k == n - 1 ? 0 : io; }
}

static void add_periodic(long period, long cpu, int njob) {
  Task *t = &T[NT++];
  memset(t, 0, sizeof *t);
  t->nph = njob; t->weight = 1024; t->period = period;
  for (int k = 0; k < njob; k++) t->cpu[k] = cpu;
}

/* 负载全部由固定的种子生成，换一台机器也是同一组任务 */
static void workload(const char *w) {
  NT = 0;
  if (!strcmp(w, "convoy")) {              /* 护航效应最小的例子：一长两短 */
    add(0, 100000000, 1024); add(0, 10000000, 1024); add(0, 10000000, 1024);
  } else if (!strcmp(w, "mix") || !strcmp(w, "inter")) {
    for (int i = 0; i < 12; i++) add(rnd_range(0, 30000000), rnd_range(1000000, 8000000), 1024);
    for (int i = 0; i < 4; i++) add(rnd_range(0, 30000000), rnd_range(60000000, 200000000), 1024);
    if (!strcmp(w, "inter"))
      for (int i = 0; i < 4; i++) add_inter(rnd_range(0, 20000000), 100, 200000, 5000000, 1024);
  } else if (!strcmp(w, "equal")) {
    for (int i = 0; i < 4; i++) add(0, 400000000, 1024);
  } else if (!strcmp(w, "weight")) {       /* 权重 1:2:4:8，活儿多到在观察窗口里做不完 */
    for (int i = 0; i < 4; i++) add(0, 10000000000L, 1024 << i);
  } else if (!strcmp(w, "game")) {         /* 两个老实的长任务，加一个钻空子的 */
    add(0, 300000000, 1024); add(0, 300000000, 1024);
    add_inter(0, 77, 3900000, 100000, 1024);
  } else if (!strcmp(w, "rt") || !strcmp(w, "rtbg")) {  /* 三个周期任务，利用率合计 0.958 */
    add_periodic(5000000, 2000000, 77);
    add_periodic(7000000, 2000000, 55);
    add_periodic(11000000, 3000000, 35);
    if (!strcmp(w, "rtbg")) add(0, 10000000000L, 1024);  /* 再加一个只想抢处理器的后台任务 */
  } else { fprintf(stderr, "unknown workload %s\n", w); exit(2); }
}

static long next_event(void) {
  long t = INF;
  for (int i = 0; i < NT; i++) {
    if (T[i].st == NEW && T[i].arrive < t) t = T[i].arrive;
    if (T[i].st == WAIT && T[i].ready_at < t) t = T[i].ready_at;
  }
  return t;
}

/* 把到了时间的任务放进就绪集合 */
static void release(void) {
  for (int i = 0; i < NT; i++) {
    if (T[i].st == NEW && T[i].arrive <= now) {
      T[i].st = READY; T[i].left = T[i].cpu[0]; T[i].ready_at = now;
      T[i].deadline = T[i].period ? T[i].period : INF;  /* 没有截止时间的排在最后 */
      policy_wake(i);
    } else if (T[i].st == WAIT && T[i].ready_at <= now) {
      T[i].st = READY; T[i].ready_at = now; policy_wake(i);
    }
  }
}

static void finish_phase(int i) {
  Task *t = &T[i];
  if (t->period) {                          /* 周期任务：一个作业做完，等下一个周期 */
    if (now > t->deadline) t->late++;
    t->ph++;
    if (t->ph >= t->nph) { t->st = DONE; t->finish = now; return; }
    t->left = t->cpu[t->ph];
    t->st = WAIT; t->ready_at = (long)t->ph * t->period;
    t->deadline = t->ready_at + t->period;
    return;
  }
  if (t->ph + 1 >= t->nph) { t->st = DONE; t->finish = now; return; }
  policy_sleep(i);
  t->st = WAIT; t->ready_at = now + t->io[t->ph];
  t->ph++; t->left = t->cpu[t->ph];
}

int main(int argc, char **argv) {
  if (argc < 3) { fprintf(stderr, "usage: sim <policy> <workload> [quantum_ns] [switch_ns]\n"); return 2; }
  POL = argv[1];
  if (argc > 3) QUANTUM = atol(argv[3]);
  if (argc > 4) SWITCH_NS = atol(argv[4]);
  if (getenv("TRACE")) trace = 1;
  workload(argv[2]);
  policy_init();
  for (int i = 0; i < NT; i++) T[i].first_run = -1;

  int prev = -1, done = 0;
  long switches = 0;
  const char *h = getenv("HORIZON_MS");      /* 只看前这么久，用来量稳态下的份额 */
  long horizon = h ? atol(h) * 1000000 : 0;
  while (done < NT) {
    if (horizon && now >= horizon) break;
    release();
    int i = policy_pick();
    if (i < 0) {                            /* 没人可跑，时间跳到下一个事件 */
      long nx = next_event();
      if (nx == INF) break;
      now = nx > now ? nx : now + 1;
      continue;
    }
    if (i != prev) { switches++; now += SWITCH_NS; release(); }
    long w = now - T[i].ready_at;
    T[i].waitsum += w; T[i].waitcnt++; T[i].runs++;
    if (w > T[i].maxwait) T[i].maxwait = w;
    if (T[i].first_run < 0) T[i].first_run = now;
    T[i].st = RUN;
    long run = policy_slice(i);
    if (run > T[i].left) run = T[i].left;
    if (policy_preemptive()) {               /* 抢占式策略在下一个事件处重新决定 */
      long nx = next_event() - now;
      if (nx > 0 && nx < run) run = nx;
    }
    if (horizon && now + run > horizon) run = horizon - now;
    if (run <= 0) run = 1;
    now += run; T[i].left -= run; T[i].used += run;
    policy_charge(i, run);
    if (trace) printf("# %s %d %ld %ld\n", POL, i, now - run, now);
    if (T[i].left <= 0) { finish_phase(i); if (T[i].st == DONE) done++; }
    else { T[i].st = READY; T[i].ready_at = now; }
    prev = i;
  }

  /* 统计。周转时间只对有头有尾的任务算，调度延迟对每一次“就绪到真的跑上”都算。 */
  double tsum = 0, fsum = 0, wsum = 0, isum = 0; int tn = 0, wn = 0, in_ = 0;
  long maxwait = 0, late = 0, cpu_total = 0;
  for (int i = 0; i < NT; i++) {
    if (!T[i].period) { tsum += (double)(T[i].finish - T[i].arrive); fsum += (double)(T[i].first_run - T[i].arrive); tn++; }
    wsum += (double)T[i].waitsum; wn += T[i].waitcnt;
    if (T[i].inter) { isum += (double)T[i].waitsum / T[i].waitcnt; in_++; }
    if (T[i].maxwait > maxwait) maxwait = T[i].maxwait;
    late += T[i].late; cpu_total += T[i].used;
  }
  /* 公平性用份额与权重之比的最大最小值衡量：完全按权重分配时两者都是 1 */
  double lo = 1e9, hi = 0, wtot = 0;
  for (int i = 0; i < NT; i++) wtot += T[i].weight;
  for (int i = 0; i < NT; i++) {
    double share = (double)T[i].used / cpu_total, want = T[i].weight / wtot;
    double r = share / want;
    if (r < lo) lo = r;
    if (r > hi) hi = r;
  }
  printf("pol=%s wl=%s n=%d q_ms=%.3f turn_ms=%.2f first_ms=%.2f delay_ms=%.3f "
         "maxdelay_ms=%.2f switches=%ld over_ms=%.2f span_ms=%.2f busy=%.4f "
         "fair_lo=%.3f fair_hi=%.3f late=%ld",
         POL, argv[2], NT, QUANTUM / 1e6, tn ? tsum / tn / 1e6 : 0, tn ? fsum / tn / 1e6 : 0,
         wsum / wn / 1e6, (double)maxwait / 1e6, switches, switches * SWITCH_NS / 1e6,
         now / 1e6, (double)cpu_total / now, lo, hi, late);
  if (in_) printf(" inter_ms=%.3f", isum / in_ / 1e6);
  for (int i = 0; i < NT && i < 4; i++)
    printf(" u%d=%.1f f%d=%.1f", i, T[i].used / 1e6, i, (T[i].finish - T[i].arrive) / 1e6);
  printf("\n");
  return 0;
}
