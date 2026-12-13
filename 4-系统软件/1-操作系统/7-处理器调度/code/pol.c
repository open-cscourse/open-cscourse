/* 各种调度策略。每个策略只回答三个问题：挑谁、让它连续跑多久、跑完以后怎么记账。
   引擎在 sim.c 里，与策略无关，所以换策略的时候别的东西一个字也不用改。 */
#include <stdlib.h>
#include <string.h>
#include "sim.h"

const char *POL = "fcfs";

#define LEVELS 4                           /* 多级反馈队列的级数 */
#define BIG    (1L << 20)                  /* 步幅调度里用来换算步幅的大常数 */
static long BOOST = 100000000;             /* 每隔 100 毫秒把所有任务提回最高级 */
                                           /* 环境变量 BOOST_MS 可以改掉它，设成 0 就是不提升 */
static long boost_at;

static int eq(const char *s) { return strcmp(POL, s) == 0; }

/* 还要算多久才算完，预知运行长度的策略才用得上它 */
static long remain(int i) {
  long r = T[i].left;
  for (int k = T[i].ph + 1; k < T[i].nph; k++) r += T[i].cpu[k];
  return r;
}

static long total(int i) {
  long r = 0;
  for (int k = 0; k < T[i].nph; k++) r += T[i].cpu[k];
  return r;
}

/* 先来先服务：就绪集合里排队排得最久的那个，一直跑到它自己停下来 */
static int pick_fcfs(void) {
  int best = -1;
  for (int i = 0; i < NT; i++)
    if (is_ready(i) && (best < 0 || T[i].ready_at < T[best].ready_at)) best = i;
  return best;
}

/* 最短剩余时间优先比的是还剩多少活，短作业优先比的是总长度。两者都要求预先知道运行长度 */
static long key_short(int i) { return eq("sjf") ? total(i) : remain(i); }

static int pick_srtf(void) {
  int best = -1;
  for (int i = 0; i < NT; i++)
    if (is_ready(i) && (best < 0 || key_short(i) < key_short(best))) best = i;
  return best;
}

/* 多级反馈队列：先比级别，同级按先来后到。不知道运行长度，就先当短作业放进最高级，
   用完一个时间片降一级；每隔 BOOST 把所有任务提回最高级，免得低级的饿死。 */
static int pick_mlfq(void) {
  if (BOOST && now >= boost_at) {
    for (int i = 0; i < NT; i++) { T[i].level = 0; T[i].q_used = 0; }
    boost_at = now + BOOST;
  }
  int best = -1;
  for (int i = 0; i < NT; i++) {
    if (!is_ready(i)) continue;
    if (best < 0 || T[i].level < T[best].level ||
        (T[i].level == T[best].level && T[i].ready_at < T[best].ready_at)) best = i;
  }
  return best;
}

/* 彩票调度：按权重抽签，赢的那个跑一个时间片。长期看份额与票数成正比 */
static int pick_lottery(void) {
  long sum = 0;
  for (int i = 0; i < NT; i++) if (is_ready(i)) sum += T[i].weight;
  if (sum == 0) return -1;
  long win = (long)(rnd() % (unsigned long)sum);
  for (int i = 0; i < NT; i++)
    if (is_ready(i) && (win -= T[i].weight) < 0) return i;
  return -1;
}

/* 步幅调度：步幅与权重成反比，每跑满一个时间片就把自己的行程加上一个步幅，
   总是挑行程最小的，于是不必靠大数定律，短期内份额也严格按权重分 */
static int pick_stride(void) {
  int best = -1;
  for (int i = 0; i < NT; i++)
    if (is_ready(i) && (best < 0 || T[i].pass < T[best].pass)) best = i;
  return best;
}

/* 虚拟运行时间：谁的虚拟时间最少谁先跑。真实跑过的时间按权重折算成虚拟时间，
   权重大的那只钟走得慢，于是公平分享虚拟时间就等于按权重分享真实时间 */
static int pick_vrt(void) {
  int best = -1;
  for (int i = 0; i < NT; i++)
    if (is_ready(i) && (best < 0 || T[i].vrt < T[best].vrt)) best = i;
  return best;
}

/* 理想流体系统此刻的虚拟时间，即各任务虚拟时间按权重的加权平均 */
static long avg_vrt(void) {
  long sw = 0, sv = 0;
  for (int i = 0; i < NT; i++)
    if (is_ready(i)) { sw += T[i].weight; sv += T[i].vrt * T[i].weight; }
  return sw ? sv / sw : 0;
}

/* EEVDF：只在还欠着服务的任务里挑，即虚拟时间不超过 V 的那些，
   再从中取虚拟截止时间最早的。前一个条件管公平，后一个条件管延迟 */
static int pick_eevdf(void) {
  long V = avg_vrt();
  int best = -1;
  for (int i = 0; i < NT; i++) {
    if (!is_ready(i) || T[i].vrt > V) continue;
    if (best < 0 || T[i].vdl < T[best].vdl) best = i;
  }
  return best < 0 ? pick_vrt() : best;
}

/* 单调速率：周期越短优先级越高，优先级在运行期间不变 */
static int pick_rms(void) {
  int best = -1;
  for (int i = 0; i < NT; i++) {
    if (!is_ready(i)) continue;
    long p = T[i].period ? T[i].period : INF;          /* 不是周期任务的排在最后 */
    if (best < 0 || p < (T[best].period ? T[best].period : INF)) best = i;
  }
  return best;
}

/* 最早截止时间优先：绝对截止时间最近的那个，优先级随时间变化 */
static int pick_edf(void) {
  int best = -1;
  for (int i = 0; i < NT; i++)
    if (is_ready(i) && (best < 0 || T[i].deadline < T[best].deadline)) best = i;
  return best;
}

void policy_init(void) {
  const char *b = getenv("BOOST_MS");
  if (b) BOOST = atol(b) * 1000000;
  boost_at = BOOST ? BOOST : INF;
  for (int i = 0; i < NT; i++) {
    T[i].level = 0; T[i].q_used = 0; T[i].pass = 0; T[i].vrt = 0; T[i].vlag = 0;
    T[i].vdl = QUANTUM * 1024 / T[i].weight;
  }
}

int policy_pick(void) {
  if (eq("fcfs") || eq("rr")) return pick_fcfs();
  if (eq("sjf") || eq("srtf")) return pick_srtf();
  if (eq("mlfq")) return pick_mlfq();
  if (eq("lottery")) return pick_lottery();
  if (eq("stride")) return pick_stride();
  if (eq("vrt")) return pick_vrt();
  if (eq("eevdf")) return pick_eevdf();
  if (eq("rms")) return pick_rms();
  if (eq("edf")) return pick_edf();
  return pick_fcfs();
}

long policy_slice(int i) {
  if (eq("mlfq")) return (QUANTUM << T[i].level) - T[i].q_used;
  if (eq("stride")) return QUANTUM - T[i].q_used;
  if (eq("rr") || eq("lottery") || eq("vrt") || eq("eevdf")) return QUANTUM;
  return INF;                               /* 其余策略不主动把任务切下来 */
}

void policy_charge(int i, long ran) {
  if (eq("mlfq")) {
    T[i].q_used += ran;
    if (T[i].q_used >= (QUANTUM << T[i].level)) {
      if (T[i].level < LEVELS - 1) T[i].level++;
      T[i].q_used = 0;
    }
  } else if (eq("stride")) {
    T[i].q_used += ran;
    while (T[i].q_used >= QUANTUM) { T[i].q_used -= QUANTUM; T[i].pass += BIG / T[i].weight; }
  } else if (eq("vrt") || eq("eevdf")) {
    T[i].vrt += ran * 1024 / T[i].weight;
    if (T[i].vrt >= T[i].vdl) T[i].vdl = T[i].vrt + QUANTUM * 1024 / T[i].weight;
  }
}

/* 一个任务离开就绪集合去等 I/O。EEVDF 在这时记下它的滞后，即理想流体系统
   欠它的那部分服务，醒来时再按这个滞后把它放回去。 */
void policy_sleep(int i) {
  if (eq("eevdf")) T[i].vlag = avg_vrt() - T[i].vrt;
}

/* 一个任务进入就绪集合。睡了很久的任务虚拟时间严重落后，照原样放回去会把处理器
   全部占走，所以要重新安置它：虚拟运行时间的做法是直接抹平到当前的虚拟时间，
   EEVDF 则还它一个不超过一个时间片的滞后，于是它醒来就有资格、截止时间也靠前。 */
void policy_wake(int i) {
  if (eq("mlfq")) { T[i].q_used = 0; return; }
  if (eq("stride")) {
    long m = INF;
    for (int k = 0; k < NT; k++) if (k != i && is_ready(k) && T[k].pass < m) m = T[k].pass;
    if (m != INF && T[i].pass < m) T[i].pass = m;
  }
  if (eq("vrt") || eq("eevdf")) {
    long V = avg_vrt(), vslice = QUANTUM * 1024 / T[i].weight, lag = 0;
    if (eq("eevdf")) lag = T[i].vlag > vslice ? vslice : (T[i].vlag < -vslice ? -vslice : T[i].vlag);
    if (T[i].vrt < V - lag) T[i].vrt = V - lag;
    T[i].vdl = T[i].vrt + vslice;
  }
}

int policy_preemptive(void) { return !(eq("fcfs") || eq("sjf")); }
