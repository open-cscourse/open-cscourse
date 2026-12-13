/* 第 1 步：在同一个线程里的两条执行流之间来回跳，量出一次切换的周期数与保存的字节数，
   再与 ucontext、内核线程、跨进程的切换代价对照。用法：t1 self | ucontext | kernel | proc */
#include "common.h"
#include <pthread.h>
#include <ucontext.h>
#include <sys/wait.h>
#include <stdint.h>

void sw(void **save_sp, void **load_sp);     /* 在 sw.S 里 */
void sw_start(void);

enum { NREG = 6, FRAME = (NREG + 1) * 8 };   /* 六个被调用者保存寄存器加一个返回地址 */
#define STK (64 * 1024)

/* 一条执行流要记的全部东西，就是它被挂起时的那个栈指针 */
typedef struct { void *sp; char *stack; } Flow;

static Flow flow[2];
static long nswitch, budget;

/* 在 f 的栈底伪造一个现场：弹出六个寄存器、再 ret 就会跳到 entry */
static void flow_init(Flow *f, void (*entry)(void), void *arg) {
  f->stack = aligned_alloc(16, STK);
  char *top = f->stack + STK;                /* 栈从高地址往低地址长 */
  void **sp = (void **)top;
  *--sp = (void *)sw_start;                  /* ret 取走它，跳到跳板 */
  *--sp = NULL;                              /* %rbp */
  *--sp = NULL;                              /* %rbx */
  *--sp = arg;                               /* %r12：跳板把它放进第一个参数寄存器 */
  *--sp = (void *)entry;                     /* %r13：跳板跳到它 */
  *--sp = NULL;                              /* %r14 */
  *--sp = NULL;                              /* %r15 */
  f->sp = sp;
}

static Flow host;                            /* 主执行流，它的栈指针也要有地方放 */

/* ---- 真正用来测量的那一对执行流 ---- */
static void runner(void *a) {
  long me = (long)a;
  for (long i = 0; i < budget; i++) {
    nswitch++;
    sw(&flow[me].sp, &flow[1 - me].sp);
  }
  /* 数完了，切回主执行流 */
  sw(&flow[me].sp, &host.sp);
}

static double measure_self(long n) {
  double best = 1e30;
  for (int r = 0; r < 7; r++) {              /* 多轮取最小值 */
    nswitch = 0;
    budget = n;
    flow_init(&flow[0], (void (*)(void))runner, (void *)0L);
    flow_init(&flow[1], (void (*)(void))runner, (void *)1L);
    uint64_t c0 = __rdtsc();
    sw(&host.sp, &flow[0].sp);
    uint64_t d = __rdtsc() - c0;
    free(flow[0].stack);
    free(flow[1].stack);
    double per = (double)d / nswitch;
    if (per < best) best = per;
  }
  return best;
}

/* ---- ucontext 版，用同一对执行流的写法 ---- */
static ucontext_t uc[2], uhost;
static long ubudget;
static void urunner(long me) {
  for (long i = 0; i < ubudget; i++) swapcontext(&uc[me], &uc[1 - me]);
  swapcontext(&uc[me], &uhost);
}

static volatile double ubest;                /* volatile：makecontext 之后编译器不保证普通局部变量还在 */

static double measure_uc(long n) {
  static char us[2][STK];
  ubest = 1e30;
  for (int r = 0; r < 7; r++) {
    ubudget = n;
    for (int i = 0; i < 2; i++) {
      getcontext(&uc[i]);
      uc[i].uc_stack.ss_sp = us[i];
      uc[i].uc_stack.ss_size = STK;
      uc[i].uc_link = &uhost;
      makecontext(&uc[i], (void (*)(void))urunner, 1, i);
    }
    uint64_t c0 = __rdtsc();
    swapcontext(&uhost, &uc[0]);
    double per = (double)(__rdtsc() - c0) / (2 * n);
    if (per < ubest) ubest = per;
  }
  return ubest;
}

/* ---- 内核线程版：两个线程绑在同一个核上，用一对管道来回传一个字节 ---- */
static int pf[2][2];
static long kbudget;
static void *kpong(void *a) {
  (void)a;
  pin(0);
  char c;
  for (long i = 0; i < kbudget; i++) {
    if (read(pf[0][0], &c, 1) != 1) break;
    if (write(pf[1][1], &c, 1) != 1) break;
  }
  return NULL;
}

static double measure_kernel(long n, int cross) {
  double best = 1e30;
  for (int r = 0; r < 9; r++) {
    kbudget = n;
    if (pipe(pf[0]) || pipe(pf[1])) exit(2);
    pin(0);
    pthread_t th;
    pid_t kid = -1;
    if (cross) {                             /* 跨进程：另一端是子进程 */
      kid = fork();
      if (kid == 0) { kpong(NULL); _exit(0); }
    } else {
      pthread_create(&th, NULL, kpong, NULL);
    }
    char c = 1;
    uint64_t c0 = __rdtsc();
    for (long i = 0; i < n; i++) {
      if (write(pf[0][1], &c, 1) != 1) break;
      if (read(pf[1][0], &c, 1) != 1) break;
    }
    uint64_t d = __rdtsc() - c0;
    if (cross) waitpid(kid, NULL, 0); else pthread_join(th, NULL);
    for (int i = 0; i < 2; i++) { close(pf[i][0]); close(pf[i][1]); }
    double per = (double)d / (2 * n);        /* 一次往返里有两次切换 */
    if (per < best) best = per;
  }
  return best;
}

int main(int argc, char **argv) {
  const char *mode = argc > 1 ? argv[1] : "self";
  long n = argc > 2 ? atol(argv[2]) : 200000;
  pin(0);
  if (!strcmp(mode, "self")) {
    double per = measure_self(n);
    printf("mode=self switches=%ld cycles=%.1f bytes=%d regs=%d ns=%.1f\n",
           2 * n, per, FRAME, NREG, per / 2.2);
  } else if (!strcmp(mode, "ucontext")) {
    double per = measure_uc(n);
    printf("mode=ucontext cycles=%.0f ns=%.0f\n", per, per / 2.2);
  } else if (!strcmp(mode, "kernel")) {
    double per = measure_kernel(n / 20, 0);
    printf("mode=kernel cycles=%.0f ns=%.0f\n", per, per / 2.2);
  } else if (!strcmp(mode, "proc")) {
    double per = measure_kernel(n / 20, 1);
    printf("mode=proc cycles=%.0f ns=%.0f\n", per, per / 2.2);
  } else return 1;
  return 0;
}
