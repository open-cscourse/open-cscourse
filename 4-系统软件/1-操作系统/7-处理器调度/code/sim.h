/* 调度模拟器共用的数据结构。时间一律用以纳秒为单位的整数表示，
   随机数用自带的 xorshift，同一个种子在任何机器上给出同一组负载。 */
#ifndef SIM_H
#define SIM_H

#define MAXT   64                          /* 最多模拟多少个任务 */
#define MAXPH  512                         /* 一个任务最多分成多少个计算段 */
#define INF    ((long)1 << 50)

enum { NEW, READY, RUN, WAIT, DONE };

typedef struct {
  long arrive;                             /* 到达时刻 */
  int  nph;                                /* 计算段的个数 */
  long cpu[MAXPH], io[MAXPH];              /* 每段要算多久，算完等多久 I/O */
  int  weight;                             /* 权重，按份额分配时用，1024 为基准 */
  long period;                             /* 周期任务的周期，0 表示不是周期任务 */
  int  inter;                              /* 是不是交互型任务，只用来分开统计 */
  /* 以下是模拟过程中的状态 */
  int  st, ph, level, waitcnt, late, runs;
  long left, ready_at, first_run, finish, used, waitsum;
  long q_used, pass, vrt, vdl, vlag, deadline, maxwait;
} Task;

extern Task T[MAXT];
extern int  NT;
extern long SWITCH_NS;                     /* 一次上下文切换记多少纳秒，见 4.1.6 */
extern long QUANTUM;                       /* 时间片，可由命令行改动 */
extern long now;
extern unsigned long rng_state;

unsigned long rnd(void);
long rnd_range(long lo, long hi);
int  is_ready(int i);

/* 各策略挑下一个该跑的任务，返回下标，就绪集合为空时返回 -1；
   policy_slice 给出这次最多让它连续跑多久，policy_charge 在它被切下来之后记账，
   policy_wake 在一个任务进入就绪集合时给策略一个安置它的机会。 */
void policy_init(void);
int  policy_pick(void);
long policy_slice(int i);
void policy_charge(int i, long ran);
void policy_wake(int i);
void policy_sleep(int i);
int  policy_preemptive(void);
extern const char *POL;

#endif
