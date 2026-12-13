/* 第 4 步：切换到底切了什么。自愿与被动切换的次数、切换对缓存的影响，以及换地址空间
   单独值多少。用法：t4 counts | cache <kib> | mm thread|vm|proc */
#define _GNU_SOURCE
#include "common.h"
#include <pthread.h>
#include <sys/resource.h>
#include <sys/wait.h>
#include <sys/mman.h>
#include <stdint.h>
#include <signal.h>
#include <cpuid.h>

enum { LINE = 64 };
static int pf[2][2];                         /* 两条管道，合起来是一条往返通路 */
static long budget;

static void *echo(void *a) {                 /* 对面：收一个字节，回一个字节 */
  (void)a;
  pin(0);
  char c;
  for (long i = 0; i < budget; i++) {
    if (read(pf[0][0], &c, 1) != 1) break;
    if (write(pf[1][1], &c, 1) != 1) break;
  }
  return NULL;
}

/* ---- 自愿与被动切换的次数 ---- */
static volatile int spinning = 1;
static void *spinner(void *a) {
  (void)a;
  pin(0);
  volatile long c = 0;
  while (spinning) c++;
  return NULL;
}

static void counts(void) {
  struct rusage r0, r1;
  pthread_t th;
  pin(0);
  budget = 20000;
  if (pipe(pf[0]) || pipe(pf[1])) exit(2);
  pthread_create(&th, NULL, echo, NULL);
  getrusage(RUSAGE_THREAD, &r0);
  char c = 1;
  for (long i = 0; i < budget; i++) {        /* 每一次往返，本线程都要在 read 上睡一次 */
    if (write(pf[0][1], &c, 1) != 1) break;
    if (read(pf[1][0], &c, 1) != 1) break;
  }
  getrusage(RUSAGE_THREAD, &r1);
  pthread_join(th, NULL);
  long vol = r1.ru_nvcsw - r0.ru_nvcsw, inv = r1.ru_nivcsw - r0.ru_nivcsw;

  struct rusage s0, s1;                      /* 纯计算的线程，一次系统调用也不做 */
  spinning = 1;
  pthread_create(&th, NULL, spinner, NULL);
  getrusage(RUSAGE_THREAD, &s0);
  double t = now();
  volatile long x = 0;
  while (now() - t < 1.0) x++;
  getrusage(RUSAGE_THREAD, &s1);
  spinning = 0;
  pthread_join(th, NULL);
  long vol2 = s1.ru_nvcsw - s0.ru_nvcsw, inv2 = s1.ru_nivcsw - s0.ru_nivcsw;
  printf("mode=counts roundtrips=%ld block_vol=%ld block_inv=%ld spin_vol=%ld spin_inv=%ld"
         " slice_ms=%.1f\n", budget, vol, inv, vol2, inv2, inv2 ? 1000.0 / inv2 : 0);
}

/* ---- 切换对缓存的影响 ---- */
/* 两条线程各有一个大小相同的环，绑在同一个核上轮流跑。每次被切回来之后走完一整圈，
   量一步要多少纳秒。访问用指针追逐，下一个地址要等上一次的结果，处理器无法预取，
   所以每一步的时间就是一次访存的延迟。环由 Sattolo 算法生成，所有节点恰在一个环上。 */
typedef union { size_t next; char pad[LINE]; } Node;   /* 一个节点恰好占一个缓存块 */

static Node *ringA, *ringB;
static size_t nodes;
static long sweeps;

static void make_ring(Node *a, size_t n) {   /* 与 3.3.1 测延迟用的是同一种环 */
  size_t *perm = malloc(n * sizeof *perm);
  for (size_t i = 0; i < n; i++) perm[i] = i;
  for (size_t i = n - 1; i > 0; i--) {
    size_t j = (size_t)random() % i;
    size_t t = perm[i];
    perm[i] = perm[j];
    perm[j] = t;
  }
  for (size_t i = 0; i < n; i++) a[perm[i]].next = perm[(i + 1) % n];
  free(perm);
}

static volatile size_t sink;
static size_t lap(Node *a) {                 /* 走完一整圈，返回落脚点免得被优化掉 */
  size_t p = 0;
  for (size_t i = 0; i < nodes; i++) p = a[p].next;
  return p;
}

static void *partner(void *a) {              /* 对面：每被切回来一次就把自己那个环走一圈 */
  (void)a;
  pin(0);
  char c;
  for (long i = 0; i < sweeps; i++) {
    if (read(pf[0][0], &c, 1) != 1) break;
    sink += lap(ringB);
    if (write(pf[1][1], &c, 1) != 1) break;
  }
  return NULL;
}

static double cache_bench(int with_partner) {
  double best = 1e30;
  for (int r = 0; r < 7; r++) {
    pthread_t th;
    sweeps = 400;
    if (with_partner) {
      if (pipe(pf[0]) || pipe(pf[1])) exit(2);
      pthread_create(&th, NULL, partner, NULL);
    }
    char c = 1;
    sink += lap(ringA);                      /* 先走一圈，让工作集进到缓存里 */
    double acc = 0;
    for (long i = 0; i < sweeps; i++) {
      if (with_partner) {                    /* 让对面上来走一圈，再切回自己 */
        if (write(pf[0][1], &c, 1) != 1) break;
        if (read(pf[1][0], &c, 1) != 1) break;
      }
      double t0 = now();                     /* 只计这一圈的时间，不含管道那两次调用 */
      sink += lap(ringA);
      acc += now() - t0;
    }
    double per = acc / sweeps / (double)nodes * 1e9;
    if (with_partner) {
      pthread_join(th, NULL);
      for (int i = 0; i < 2; i++) { close(pf[i][0]); close(pf[i][1]); }
    }
    if (per < best) best = per;
  }
  return best;
}

/* ---- 换地址空间单独值多少 ---- */
static int child_fn(void *a) {               /* 给 clone 用的入口 */
  (void)a;
  echo(NULL);
  _exit(0);
}

/* 量一轮：对面按 kind 造出来，与我们用一对管道往返，返回每次切换的周期数 */
static double mm_round(const char *kind) {
  budget = 20000;
  if (pipe(pf[0]) || pipe(pf[1])) exit(2);
  pin(0);
  pthread_t th;
  pid_t kid = -1;
  char *cstk = NULL;
  if (!strcmp(kind, "thread")) {             /* 同一个进程里的两条线程，地址空间不换 */
    pthread_create(&th, NULL, echo, NULL);
  } else if (!strcmp(kind, "vm")) {          /* 两个任务共享地址空间，但不在同一个线程组里 */
    cstk = mmap(NULL, 1 << 20, PROT_READ | PROT_WRITE,
                MAP_PRIVATE | MAP_ANONYMOUS | MAP_STACK, -1, 0);
    kid = clone(child_fn, cstk + (1 << 20), CLONE_VM | CLONE_FILES | SIGCHLD, NULL);
  } else {                                   /* 两个进程，各有各的页表 */
    kid = fork();
    if (kid == 0) child_fn(NULL);
  }
  char c = 1;
  uint64_t c0 = __rdtsc();
  for (long i = 0; i < budget; i++) {
    if (write(pf[0][1], &c, 1) != 1) break;
    if (read(pf[1][0], &c, 1) != 1) break;
  }
  uint64_t d = __rdtsc() - c0;
  if (kid > 0) waitpid(kid, NULL, __WALL); else pthread_join(th, NULL);
  if (cstk) munmap(cstk, 1 << 20);
  for (int i = 0; i < 2; i++) { close(pf[i][0]); close(pf[i][1]); }
  return (double)d / (2 * budget);           /* 一次往返里有两次切换 */
}

/* 三种造法交错着轮流测，这样机器上别的负载对三者的影响相同，各自取最小值 */
static void mm_bench(void) {
  static const char *kinds[3] = { "thread", "vm", "proc" };
  double best[3] = { 1e30, 1e30, 1e30 };
  for (int r = 0; r < 15; r++)
    for (int k = 0; k < 3; k++) {
      double per = mm_round(kinds[k]);
      if (per < best[k]) best[k] = per;
    }
  printf("mode=mm thread_cycles=%.0f vm_cycles=%.0f proc_cycles=%.0f"
         " proc_extra=%.0f proc_extra_ns=%.0f\n",
         best[0], best[1], best[2], best[2] - best[1], (best[2] - best[1]) / 2.2);
}

/* ---- 浮点与向量的那一份现场有多大、存一次要多久 ---- */
static void fpu_info(void) {
  unsigned a, b, c, d;
  __cpuid_count(0x0d, 0, a, b, c, d);        /* 叶 0DH 子叶 0：XSAVE 区域的大小 */
  unsigned enabled = b, supported = c;
  unsigned long long xcr0 = _xgetbv(0);
  static char area[4096] __attribute__((aligned(64)));
  double best = 1e30;
  for (int r = 0; r < 7; r++) {              /* 存一次再取一次要多少周期 */
    uint64_t c0 = __rdtsc();
    for (int i = 0; i < 1000; i++) {
      _xsave64(area, xcr0);
      _xrstor64(area, xcr0);
    }
    double per = (double)(__rdtsc() - c0) / 1000;
    if (per < best) best = per;
  }
  printf("mode=fpu xcr0=0x%llx enabled_bytes=%u supported_bytes=%u"
         " int_bytes=%d save_restore_cycles=%.0f\n",
         xcr0, enabled, supported, (6 + 1) * 8, best);
}

int main(int argc, char **argv) {
  const char *mode = argc > 1 ? argv[1] : "counts";
  if (!strcmp(mode, "counts")) counts();
  else if (!strcmp(mode, "fpu")) fpu_info();
  else if (!strcmp(mode, "cache")) {
    size_t kib = (size_t)(argc > 2 ? atol(argv[2]) : 64);
    nodes = kib * 1024 / LINE;
    ringA = aligned_alloc(LINE, nodes * sizeof(Node));
    ringB = aligned_alloc(LINE, nodes * sizeof(Node));
    srandom(12345);
    make_ring(ringA, nodes);
    make_ring(ringB, nodes);
    pin(0);
    double alone = cache_bench(0), shared = cache_bench(1);
    printf("mode=cache wss_kib=%zu nodes=%zu alone_ns=%.2f switched_ns=%.2f ratio=%.2f\n",
           kib, nodes, alone, shared, shared / alone);
  } else if (!strcmp(mode, "mm")) {
    mm_bench();
  } else return 1;
  return 0;
}
