/* 优先级反转，以及实时策略的行为。三条线程绑在同一个核上：低优先级的那条先拿到锁，
   中优先级的那条只管空转，高优先级的那条等这把锁，于是高优先级的那条被中优先级的拖住。
   普通用户拿不到实时优先级，所以默认用 SCHED_IDLE 当“低优先级”：它的权重只有 3，而
   普通任务是 1024，悬殊足以把现象放出来。带 rt 的几个模式用真正的 SCHED_FIFO，
   需要 CAP_SYS_NICE，拿不到就跳过。
   用法：./rt inv [pi] | ./rt rtinv [pi] | ./rt fifo | ./rt rr */
#define _GNU_SOURCE
#include <errno.h>
#include <pthread.h>
#include <sched.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

#define CPU 3
static pthread_mutex_t lk;
static volatile int go, holder_in, stop;
static double t_block, t_got, t_acq, t_rel, mid_secs = 3.0;
static long holder_prio;
static int use_rt;

/* 读本线程在 /proc 里的调度信息，用来看优先级继承到底改了什么 */
static long my_sched(const char *key) {
  FILE *f = fopen("/proc/thread-self/sched", "r");
  char line[256]; long v = -1;
  if (!f) return -1;
  while (fgets(line, sizeof line, f))
    if (!strncmp(line, key, strlen(key))) { char *p = strrchr(line, ':'); if (p) v = atol(p + 1); break; }
  fclose(f);
  return v;
}

static void pin(void) {
  cpu_set_t s; CPU_ZERO(&s); CPU_SET(CPU, &s);
  if (sched_setaffinity(0, sizeof s, &s) < 0) { perror("setaffinity"); exit(1); }
}

/* 三条线程的“优先级”：用实时策略时是 FIFO 的 1、2、3，否则低的那条用 SCHED_IDLE */
static int setprio(int level) {
  struct sched_param sp = {0};
  if (use_rt) { sp.sched_priority = level; return sched_setscheduler(0, SCHED_FIFO, &sp); }
  if (level == 1) return sched_setscheduler(0, SCHED_IDLE, &sp);
  return 0;
}

static double wall(void) {
  struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t);
  return t.tv_sec + t.tv_nsec / 1e9;
}

static void work(double secs) {
  volatile long c = 0; double t0 = wall();
  while (wall() - t0 < secs && !stop) for (int k = 0; k < 2000; k++) c++;
}

/* 低优先级：拿着锁做一段要花时间的活 */
static void *holder(void *a) {
  (void)a; setprio(1); pin();   /* 先定策略再绑核：绑完核再降优先级就挤不进去了 */
  pthread_mutex_lock(&lk);
  t_acq = wall(); holder_in = 1;
  work(0.20);                               /* 临界区里要算 0.2 秒 */
  holder_prio = my_sched("prio");           /* 还拿着锁的时候，自己的优先级是多少 */
  t_rel = wall();
  pthread_mutex_unlock(&lk);
  return NULL;
}

/* 中优先级：什么锁也不要，只是不停地算 */
static void *middle(void *a) {
  (void)a; setprio(2); pin();
  while (!go) ;
  work(mid_secs);
  return NULL;
}

/* 高优先级：等那把锁，记下自己等了多久 */
static void *waiter(void *a) {
  (void)a; setprio(3); pin();
  while (!holder_in) ;
  t_block = wall();
  pthread_mutex_lock(&lk);
  t_got = wall();
  pthread_mutex_unlock(&lk);
  stop = 1;
  return NULL;
}

/* 跑一轮：低优先级的拿到锁，中优先级的空转，高优先级的等锁 */
static void one_round(int pi) {
  pthread_mutexattr_t at;
  pthread_mutexattr_init(&at);
  if (pi) pthread_mutexattr_setprotocol(&at, PTHREAD_PRIO_INHERIT);
  pthread_mutex_init(&lk, &at);
  pthread_t h, m, w;
  go = holder_in = stop = 0;
  pthread_create(&h, NULL, holder, NULL);
  while (!holder_in) ;                       /* 等低优先级的那条真的拿到锁 */
  pthread_create(&w, NULL, waiter, NULL);
  pthread_create(&m, NULL, middle, NULL);
  go = 1;
  pthread_join(h, NULL); pthread_join(w, NULL); pthread_join(m, NULL);
  pthread_mutex_destroy(&lk);
}

/* 机器上有别的负载时，中优先级那条偶尔会来不及把持锁者挤下去，一轮就测不出反转，
   所以跑三轮取最坏的一轮，这才是优先级反转真正关心的量。 */
static int inversion(int pi) {
  if (use_rt) {
    struct sched_param sp = { .sched_priority = 1 };
    if (sched_setscheduler(0, SCHED_FIFO, &sp) < 0) {
      printf("mode=rtinv pi=%d skipped=1 errno=%d\n", pi, errno);
      return 0;
    }
    sp.sched_priority = 0;
    sched_setscheduler(0, SCHED_OTHER, &sp);  /* 主线程自己退回普通策略 */
  }
  double worst = -1, cs = 0;
  long prio = 0;
  for (int r = 0; r < 3; r++) {
    one_round(pi);
    if (t_got - t_block > worst) { worst = t_got - t_block; cs = t_rel - t_acq; prio = holder_prio; }
  }
  printf("mode=%s pi=%d skipped=0 blocked_s=%.3f cs_s=%.3f holder_prio=%ld\n",
         use_rt ? "rtinv" : "inv", pi, worst, cs, prio);
  return 0;
}

/* 两条同优先级的实时线程各做同样多的活。SCHED_FIFO 不设时间片，先上来的那条
   不做完就不让出处理器，于是另一条在它做完之前一步也没有推进；SCHED_RR 则按
   时间片轮流，两条交错着推进。 */
static volatile long cnt[2];
static long snap, total_work = 1200000000;
static void *rtth(void *a) {
  long i = (long)a;
  pin();                                    /* 策略由 pthread_attr 在创建时就定好了 */
  int snapped = 0;
  while (cnt[i] < total_work) {
    for (int k = 0; k < 2000; k++) cnt[i]++;
    if (i == 0 && !snapped && cnt[0] >= total_work / 2) { snap = cnt[1]; snapped = 1; }
  }                                         /* 我做到一半的时候，对面推进了多少 */
  return NULL;
}

static int realtime(int policy) {
  const char *nm = policy == SCHED_FIFO ? "fifo" : "rr";
  struct sched_param sp = { .sched_priority = 1 };
  if (sched_setscheduler(0, policy, &sp) < 0) {
    printf("mode=%s skipped=1 errno=%d\n", nm, errno);
    return 0;
  }
  struct timespec q;
  sched_rr_get_interval(0, &q);
  pthread_attr_t at;
  pthread_attr_init(&at);
  pthread_attr_setinheritsched(&at, PTHREAD_EXPLICIT_SCHED);
  pthread_attr_setschedpolicy(&at, policy);
  pthread_attr_setschedparam(&at, &sp);
  sp.sched_priority = 0;
  sched_setscheduler(0, SCHED_OTHER, &sp);  /* 主线程退回普通策略，免得占住那个核 */
  pthread_t a, b;
  cnt[0] = cnt[1] = snap = 0;
  pthread_create(&a, &at, rtth, (void *)0);
  pthread_create(&b, &at, rtth, (void *)1);
  pthread_join(a, NULL); pthread_join(b, NULL);
  printf("mode=%s skipped=0 other_at_finish=%.3f quantum_ms=%.1f\n",
         nm, (double)snap / total_work, q.tv_sec * 1000.0 + q.tv_nsec / 1e6);
  return 0;
}

int main(int argc, char **argv) {
  const char *m = argc > 1 ? argv[1] : "inv";
  if (!strcmp(m, "inv")) return inversion(argc > 2 ? atoi(argv[2]) : 0);
  if (!strcmp(m, "rtinv")) { use_rt = 1; mid_secs = 1.0; return inversion(argc > 2 ? atoi(argv[2]) : 0); }
  if (!strcmp(m, "fifo")) { use_rt = 1; return realtime(SCHED_FIFO); }
  if (!strcmp(m, "rr")) { use_rt = 1; return realtime(SCHED_RR); }
  fprintf(stderr, "usage: rt inv [pi] | rt rtinv [pi] | rt fifo | rt rr\n");
  return 2;
}
