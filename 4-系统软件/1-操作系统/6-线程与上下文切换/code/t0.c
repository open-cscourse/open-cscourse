/* 第 0 步：同一个计算用多进程与多线程各做一遍，量出创建代价、内存占用与共享数据的难易，
   再把线程共享与私有的状态逐项打印出来。用法：t0 create | mem | share | state */
#include "common.h"
#include <pthread.h>
#include <sys/wait.h>
#include <sys/mman.h>
#include <errno.h>
#include <fcntl.h>

enum { ROUNDS = 5, NPROC = 200, NMEM = 100, NWORK = 4 };
#define LEN (1 << 20)                        /* 要相加的元素个数 */

static int *data;                            /* 被相加的数组，在 main 里分配 */
static long tsum[NWORK];                     /* 多线程版把部分和写进这里 */

static long partial(int k) {                 /* 第 k 份工作：把属于自己的那一段加起来 */
  long s = 0;
  for (int i = k * (LEN / NWORK); i < (k + 1) * (LEN / NWORK); i++) s += data[i];
  return s;
}

static void *twork(void *a) {                /* 线程版：部分和直接写进共享的全局数组 */
  long k = (long)a;
  tsum[k] = partial((int)k);
  return NULL;
}

static void *nothing(void *a) { (void)a; return NULL; }

static volatile int parking = 1;             /* 为了量栈的占用，这些线程停在那里不退出 */
static void *parked(void *a) {
  (void)a;
  while (parking) usleep(1000);
  return NULL;
}

/* 探针：把自己看到的共享状态与私有状态记下来，由主线程和另一个线程各跑一遍 */
struct rec { int *g, *heap, *stk, *err; pid_t pid, tid; int fd; char cwd[64]; };
static struct rec rec[2];
static int gvar;                             /* 全局变量，线程之间共享 */
static int *heap;                            /* 堆上的对象，线程之间共享 */

static void *probe(void *a) {
  int local = 0;                             /* 栈上的局部变量，每线程一份 */
  int i = (int)(long)a;
  errno = 0;
  close(-1);                                 /* 必定失败，给 errno 写进一个值 */
  rec[i].g = &gvar, rec[i].heap = heap, rec[i].stk = &local, rec[i].err = &errno;
  rec[i].pid = getpid(), rec[i].tid = gettid(), rec[i].fd = -1;
  if (i == 1) rec[i].fd = open("/dev/null", O_RDONLY);   /* 由 1 号线程打开 */
  if (!getcwd(rec[i].cwd, sizeof rec[i].cwd)) rec[i].cwd[0] = 0;
  return NULL;
}

/* 创建并回收 n 个什么也不做的线程，返回一个的平均耗时（微秒） */
static double thread_cost(int n) {
  pthread_t th;
  double t0 = now();
  for (int i = 0; i < n; i++) {
    if (pthread_create(&th, NULL, nothing, NULL) != 0) exit(2);
    pthread_join(th, NULL);
  }
  return (now() - t0) / n * 1e6;
}

/* 创建并回收 n 个什么也不做的进程，返回一个的平均耗时（微秒） */
static double proc_cost(int n) {
  double t0 = now();
  for (int i = 0; i < n; i++) {
    pid_t p = fork();
    if (p == 0) _exit(0);
    if (p < 0) exit(2);
    waitpid(p, NULL, 0);
  }
  return (now() - t0) / n * 1e6;
}

static double mn(double a, double b) { return a < b ? a : b; }

int main(int argc, char **argv) {
  const char *mode = argc > 1 ? argv[1] : "create";
  data = malloc(LEN * sizeof *data);
  for (int i = 0; i < LEN; i++) data[i] = i & 1023;

  if (!strcmp(mode, "create")) {
    double tp = 1e18, tt = 1e18;
    for (int r = 0; r < ROUNDS; r++) {       /* 多轮取最小值，避开调度噪声 */
      tp = mn(tp, proc_cost(NPROC));
      tt = mn(tt, thread_cost(NPROC));
    }
    printf("mode=create n=%d proc_us=%.1f thread_us=%.1f ratio=%.1f\n",
           NPROC, tp, tt, tp / tt);
  } else if (!strcmp(mode, "mem")) {
    long rss0 = status_field("VmRSS:"), vm0 = status_field("VmSize:");
    pthread_t th[NMEM];
    pthread_attr_t at;
    pthread_attr_init(&at);
    size_t ss = 0;
    pthread_attr_getstacksize(&at, &ss);     /* 默认栈大小，由 RLIMIT_STACK 决定 */
    for (int i = 0; i < NMEM; i++) pthread_create(&th[i], NULL, parked, NULL);
    usleep(200000);
    long rss1 = status_field("VmRSS:"), vm1 = status_field("VmSize:");
    long nth = status_field("Threads:");
    parking = 0;
    for (int i = 0; i < NMEM; i++) pthread_join(th[i], NULL);
    printf("mode=mem n=%d threads=%ld stack_kib=%zu vm_grow_kib=%ld rss_grow_kib=%ld"
           " vm_per_thread_kib=%ld rss_per_thread_kib=%ld\n",
           NMEM, nth, ss / 1024, vm1 - vm0, rss1 - rss0,
           (vm1 - vm0) / NMEM, (rss1 - rss0) / NMEM);
  } else if (!strcmp(mode, "share")) {
    /* 多线程版：部分和写进全局数组，主线程 join 完直接读 */
    pthread_t th[NWORK];
    double t0 = now();
    for (long k = 0; k < NWORK; k++) pthread_create(&th[k], NULL, twork, (void *)k);
    for (int k = 0; k < NWORK; k++) pthread_join(th[k], NULL);
    double tt = now() - t0;
    long st = 0;
    for (int k = 0; k < NWORK; k++) st += tsum[k];

    /* 多进程版之一：子进程写自己那份全局数组，父进程读到的还是 0 */
    memset(tsum, 0, sizeof tsum);
    for (long k = 0; k < NWORK; k++) { if (fork() == 0) { twork((void *)k); _exit(0); } }
    for (int k = 0; k < NWORK; k++) wait(NULL);
    long sbad = 0;
    for (int k = 0; k < NWORK; k++) sbad += tsum[k];

    /* 多进程版之二：先 mmap 一块匿名共享内存，子进程把部分和写进去 */
    long *shm = mmap(NULL, sizeof(long) * NWORK, PROT_READ | PROT_WRITE,
                     MAP_SHARED | MAP_ANONYMOUS, -1, 0);
    double t1 = now();
    for (long k = 0; k < NWORK; k++) { if (fork() == 0) { shm[k] = partial((int)k); _exit(0); } }
    for (int k = 0; k < NWORK; k++) wait(NULL);
    double tp = now() - t1;
    long sp = 0;
    for (int k = 0; k < NWORK; k++) sp += shm[k];
    printf("mode=share workers=%d thread_sum=%ld proc_global_sum=%ld proc_shm_sum=%ld"
           " thread_ms=%.2f proc_ms=%.2f\n", NWORK, st, sbad, sp, tt * 1e3, tp * 1e3);
  } else if (!strcmp(mode, "state")) {
    pthread_t th;
    heap = malloc(sizeof *heap);
    pthread_create(&th, NULL, probe, (void *)1);
    pthread_join(th, NULL);
    probe((void *)0);
    char b;
    int ok = read(rec[1].fd, &b, 1) >= 0;    /* 主线程能不能用 1 号线程打开的描述符 */
    printf("mode=state same_pid=%d same_tid=%d same_global=%d same_heap=%d same_stack=%d"
           " same_errno=%d same_cwd=%d fd_usable=%d\n",
           rec[0].pid == rec[1].pid, rec[0].tid == rec[1].tid,
           rec[0].g == rec[1].g, rec[0].heap == rec[1].heap, rec[0].stk == rec[1].stk,
           rec[0].err == rec[1].err, !strcmp(rec[0].cwd, rec[1].cwd), ok);
  } else {
    fprintf(stderr, "用法：t0 create|mem|share|state\n");
    return 1;
  }
  return 0;
}
