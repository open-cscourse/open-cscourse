/* 第 4 步：不要空转，去睡。
   ./m4 wait <spin|mutex> <临界区微秒数>   量出等一次锁要花掉多少墙上时间和多少处理器时间
   ./m4 futex <线程数> <每条线程的次数> <临界区微秒数>
         在子进程里跑同样的负载，父进程用 ptrace 数它发出了多少次 futex 系统调用 */
#include "bench.h"
#include <errno.h>
#include <signal.h>
#include <sys/ptrace.h>
#include <sys/syscall.h>
#include <sys/user.h>
#include <sys/wait.h>

static _Alignas(LINE) atomic_int bit;
static pthread_mutex_t mu = PTHREAD_MUTEX_INITIALIZER;
static int use_mutex;
static double cs_us = 10;
static long per = 2000;
static int nth = 2;

static void lock_it(void) {
  if (use_mutex) { pthread_mutex_lock(&mu); return; }
  for (;;) {
    while (atomic_load_explicit(&bit, memory_order_relaxed)) __builtin_ia32_pause();
    if (!atomic_exchange_explicit(&bit, 1, memory_order_acquire)) return;
  }
}

static void unlock_it(void) {
  if (use_mutex) pthread_mutex_unlock(&mu);
  else atomic_store_explicit(&bit, 0, memory_order_release);
}

/* 量一次等待的代价：持锁者进了临界区之后等待者才来要锁，于是它等的正好是临界区的长度。 */
static atomic_long phase;
static int rounds = 300;
static double w_wall, w_cpu;

static void *holder(void *a) {
  (void)a;
  pin(0);
  for (long i = 0; i < rounds; i++) {
    lock_it();
    atomic_store(&phase, 2 * i + 1);           /* 告诉等待者：我已经进来了 */
    burn_us(cs_us);
    unlock_it();
    while (atomic_load(&phase) != 2 * i + 2) __builtin_ia32_pause();
  }
  return NULL;
}

static void *waiter(void *a) {
  (void)a;
  pin(1);
  double sw = 0, sc = 0;
  for (long i = 0; i < rounds; i++) {
    while (atomic_load(&phase) != 2 * i + 1) __builtin_ia32_pause();
    double c0 = thread_cpu_us(), w0 = wall_us();
    lock_it();
    sc += thread_cpu_us() - c0;                /* 等待期间自己烧掉的处理器时间 */
    sw += wall_us() - w0;                      /* 等待期间走掉的墙上时间 */
    unlock_it();
    atomic_store(&phase, 2 * i + 2);
  }
  w_wall = sw / rounds;
  w_cpu = sc / rounds;
  return NULL;
}

/* 被跟踪的负载：nth 条线程各做 per 次加解锁，临界区长 cs_us 微秒。 */
static pthread_barrier_t gate;
static long guarded;

static void *busy_worker(void *a) {
  (void)a;
  pthread_barrier_wait(&gate);
  for (long i = 0; i < per; i++) {
    pthread_mutex_lock(&mu);
    guarded++;
    burn_us(cs_us);
    pthread_mutex_unlock(&mu);
  }
  return NULL;
}

static long count_futex(void) {
  pid_t p = fork();
  if (p == 0) {
    ptrace(PTRACE_TRACEME, 0, 0, 0);
    raise(SIGSTOP);                            /* 停下来等父进程装好选项 */
    pthread_t t[MAXT];
    pthread_barrier_init(&gate, NULL, nth);
    for (long i = 0; i < nth; i++) pthread_create(&t[i], NULL, busy_worker, (void *)i);
    for (int i = 0; i < nth; i++) pthread_join(t[i], NULL);
    _exit(0);
  }
  int st;
  waitpid(p, &st, 0);
  ptrace(PTRACE_SETOPTIONS, p, 0, PTRACE_O_TRACECLONE | PTRACE_O_TRACESYSGOOD);
  ptrace(PTRACE_SYSCALL, p, 0, 0);
  long futex = 0, alive = 1;
  while (alive > 0) {
    pid_t w = waitpid(-1, &st, __WALL);
    if (w < 0) break;
    if (WIFEXITED(st) || WIFSIGNALED(st)) { alive--; continue; }
    int sig = WSTOPSIG(st);
    if (sig == (SIGTRAP | 0x80)) {             /* 停在一次系统调用的进入或返回上 */
      struct user_regs_struct r;
      ptrace(PTRACE_GETREGS, w, 0, &r);
      if (r.orig_rax == SYS_futex) futex++;
      ptrace(PTRACE_SYSCALL, w, 0, 0);
    } else if (sig == SIGTRAP && (st >> 16) == PTRACE_EVENT_CLONE) {
      alive++;
      ptrace(PTRACE_SYSCALL, w, 0, 0);
    } else if (sig == SIGSTOP || sig == SIGTRAP) {
      ptrace(PTRACE_SYSCALL, w, 0, 0);
    } else {
      ptrace(PTRACE_SYSCALL, w, 0, sig);
    }
  }
  return futex / 2;                            /* 进入与返回各停一次，所以除以二 */
}

int main(int argc, char **argv) {
  const char *what = argc > 1 ? argv[1] : "wait";
  if (!strcmp(what, "wait")) {
    use_mutex = argc > 2 && !strcmp(argv[2], "mutex");
    if (argc > 3) cs_us = atof(argv[3]);
    pthread_t h, t;
    pthread_create(&h, NULL, holder, NULL);
    pthread_create(&t, NULL, waiter, NULL);
    pthread_join(h, NULL);
    pthread_join(t, NULL);
    printf("%s cs=%.2fus wait_wall=%.2fus wait_cpu=%.2fus\n",
           use_mutex ? "mutex" : "spin", cs_us, w_wall, w_cpu);
    return 0;
  }
  if (argc > 2) nth = atoi(argv[2]);
  if (argc > 3) per = atol(argv[3]);
  if (argc > 4) cs_us = atof(argv[4]);
  long f = count_futex();
  printf("futex nth=%d ops=%ld cs=%.2fus futex_calls=%ld per_op=%.3f\n",
         nth, (long)nth * per, cs_us, f, (double)f / (double)((long)nth * per));
  return 0;
}
