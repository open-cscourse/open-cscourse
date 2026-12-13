/* 第 3 步：换成内核线程。创建、汇合、分离，实测多核上真的并行，以及一条线程崩溃的后果。
   用法：t3 par <n> | detach | crash thread|proc */
#include "common.h"
#include <pthread.h>
#include <sys/wait.h>
#include <sys/mman.h>
#include <errno.h>
#include <signal.h>

enum { NMAX = 8 };
static volatile double spin_secs = 0.4;

static int pin_to[NMAX];                     /* 每条线程绑到哪个逻辑处理器上，-1 表示不绑 */
static long done[NMAX];                      /* 每条线程在那段时间里做完了多少次自增 */

/* 一段纯计算，不做系统调用也不碰别人的数据 */
static void *burn(void *a) {
  long me = (long)a;
  if (pin_to[me] >= 0) pin(pin_to[me]);
  volatile long c = 0;
  double t = now();
  while (now() - t < spin_secs)
    for (int k = 0; k < 2000; k++) c++;
  done[me] = c;
  return NULL;
}

static double cpu_secs(void) {
  struct timespec t;
  clock_gettime(CLOCK_PROCESS_CPUTIME_ID, &t);
  return t.tv_sec + t.tv_nsec * 1e-9;
}

static void *idle(void *a) { (void)a; return NULL; }

static volatile int parking = 1;
static void *parked(void *a) {               /* 停在那里不退出，好让别人有机会对它调用别的函数 */
  (void)a;
  while (parking) usleep(1000);
  return NULL;
}



/* 崩溃实验：由子进程来做，免得把测量程序自己带走 */
static int *volatile victim;
static volatile long progress[NMAX];

static void *counter(void *a) {
  long me = (long)a;
  double t = now();
  while (now() - t < 0.2) progress[me]++;
  return NULL;
}

static void *crasher(void *a) {
  (void)a;
  usleep(50000);
  *victim = 1;                               /* 写一个没有映射的地址 */
  return NULL;
}

int main(int argc, char **argv) {
  const char *mode = argc > 1 ? argv[1] : "par";
  if (!strcmp(mode, "par")) {
    int n = argc > 2 ? atoi(argv[2]) : 4;
    pthread_t th[NMAX];
    for (int i = 0; i < NMAX; i++) pin_to[i] = -1;
    double best = 0, bw = 0, bc = 0;
    for (int r = 0; r < 5; r++) {            /* 多轮取最好的一轮，机器上别的负载只会把它压低 */
      double c0 = cpu_secs(), w0 = now();
      for (long i = 0; i < n; i++) pthread_create(&th[i], NULL, burn, (void *)i);
      for (int i = 0; i < n; i++) pthread_join(th[i], NULL);
      double wall = now() - w0, cpu = cpu_secs() - c0;
      if (cpu / wall > best) best = cpu / wall, bw = wall, bc = cpu;
    }
    printf("mode=par n=%d wall_s=%.2f cpu_s=%.2f cpu_per_wall=%.2f\n", n, bw, bc, best);
  } else if (!strcmp(mode, "smt")) {
    /* 本机 4 个逻辑处理器坐落在 2 个物理核上，0 与 2 是一对，1 与 3 是一对。
       两条线程放在一对同胞上与放在两个核上，吞吐差多少，一测便知。 */
    pthread_t th[2];
    long best[2] = { 0, 0 };
    for (int same = 0; same < 2; same++) {
      pin_to[0] = 0;
      pin_to[1] = same ? 2 : 1;
      for (int r = 0; r < 5; r++) {
        for (long i = 0; i < 2; i++) pthread_create(&th[i], NULL, burn, (void *)i);
        for (int i = 0; i < 2; i++) pthread_join(th[i], NULL);
        if (done[0] + done[1] > best[same]) best[same] = done[0] + done[1];
      }
    }
    printf("mode=smt two_cores=%ld one_core=%ld ratio=%.2f\n",
           best[0], best[1], (double)best[0] / best[1]);
  } else if (!strcmp(mode, "detach")) {
    int det = argc > 2 && !strcmp(argv[2], "detached");
    int n = argc > 3 ? atoi(argv[3]) : 500;
    long vm0 = status_field("VmSize:");
    pthread_t *th = malloc(n * sizeof *th);
    for (int i = 0; i < n; i++) {
      pthread_create(&th[i], NULL, idle, NULL);
      if (det) pthread_detach(th[i]);        /* 分离之后退出就自己清理，不必有人来汇合 */
    }
    usleep(500000);                          /* 等它们全部退出 */
    long vm1 = status_field("VmSize:"), live = status_field("Threads:");
    /* 另起一条还在运行的线程，分离它，再去汇合：手册页说这时返回 EINVAL */
    pthread_t p;
    pthread_create(&p, NULL, parked, NULL);
    pthread_detach(p);
    int rc = pthread_join(p, NULL);
    parking = 0;
    printf("mode=detach kind=%s n=%d live=%ld vm_grow_kib=%ld vm_per_thread_kib=%ld"
           " join_detached_rc=%d einval=%d\n", det ? "detached" : "joinable", n, live,
           vm1 - vm0, (vm1 - vm0) / n, rc, EINVAL);
  } else if (!strcmp(mode, "crash")) {
    int as_thread = argc > 2 && !strcmp(argv[2], "thread");
    long *shm = mmap(NULL, sizeof(long) * NMAX, PROT_READ | PROT_WRITE,
                     MAP_SHARED | MAP_ANONYMOUS, -1, 0);
    pid_t kid = fork();
    if (kid == 0) {
      if (as_thread) {                       /* 四条线程，其中一条写坏地址 */
        pthread_t th[4];
        for (long i = 0; i < 3; i++) pthread_create(&th[i], NULL, counter, (void *)i);
        pthread_create(&th[3], NULL, crasher, NULL);
        for (int i = 0; i < 4; i++) pthread_join(th[i], NULL);
        for (int i = 0; i < 3; i++) shm[i] = progress[i];
        _exit(0);
      }
      for (long i = 0; i < 3; i++) {         /* 三个进程各自计数，另一个进程写坏地址 */
        if (fork() == 0) { counter((void *)i); shm[i] = progress[i]; _exit(0); }
      }
      if (fork() == 0) { crasher(NULL); _exit(0); }
      int st, dead = 0;
      for (int i = 0; i < 4; i++) { wait(&st); if (WIFSIGNALED(st)) dead++; }
      shm[3] = dead;
      _exit(0);
    }
    int st;
    waitpid(kid, &st, 0);
    int alive = 0;
    for (int i = 0; i < 3; i++) alive += shm[i] > 0;
    printf("mode=crash kind=%s signaled=%d signo=%d survivors=%d killed=%ld\n",
           as_thread ? "thread" : "proc", WIFSIGNALED(st), WIFSIGNALED(st) ? WTERMSIG(st) : 0,
           alive, as_thread ? 0 : shm[3]);
  } else return 1;
  return 0;
}
