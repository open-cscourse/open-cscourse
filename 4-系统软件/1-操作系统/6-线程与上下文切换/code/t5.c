/* 第 5 步：线程模型。多对一的那套在一次阻塞系统调用上栽跟头，也用不上第二个核。
   用法：t5 block user|kernel | t5 par user|kernel */
#include "common.h"
#include "co.h"
#include <pthread.h>
#include <sys/mman.h>
#include <sys/wait.h>
#include <sys/syscall.h>
#include <fcntl.h>
#include <dirent.h>

enum { NW = 3 };                             /* 工作执行流的条数 */
static volatile long count[NW];
static volatile int stop;
static int bp[2];                            /* 一条管道，数据 300 毫秒之后才到 */
static long during, after;                   /* 阻塞期间与阻塞之后别人各推进了多少 */
static double blocked_ms;

static long others(void) {
  long s = 0;
  for (int k = 0; k < NW; k++) s += count[k];
  return s;
}

static void *feeder(void *a) {               /* 一条真正的内核线程，睡够了才送来一个字节 */
  (void)a;
  usleep(300000);
  char c = 'x';
  if (write(bp[1], &c, 1) != 1) exit(2);
  return NULL;
}

/* ---- 多对一：几条执行流共用一个内核线程 ---- */
static void u_worker(void *a) {
  long me = (long)a;
  while (!stop) { count[me]++; co_yield(); }
  co_exit();
}

static void u_blocker(void *a) {
  (void)a;
  long base = others();
  double t = now();
  char c;
  if (read(bp[0], &c, 1) != 1) exit(2);      /* 阻塞系统调用：整个内核线程都停在这里 */
  blocked_ms = (now() - t) * 1e3;
  during = others() - base;
  base = others();
  t = now();
  while (now() - t < 0.05) co_yield();       /* 回来之后再让别人跑 50 毫秒，作为对照 */
  after = others() - base;
  stop = 1;
  co_exit();
}

/* ---- 一对一：每条执行流一个内核线程 ---- */
static void *k_worker(void *a) {
  long me = (long)a;
  while (!stop) count[me]++;
  return NULL;
}

static void *k_blocker(void *a) {
  (void)a;
  long base = others();
  double t = now();
  char c;
  if (read(bp[0], &c, 1) != 1) exit(2);
  blocked_ms = (now() - t) * 1e3;
  during = others() - base;
  base = others();
  usleep(50000);
  after = others() - base;
  stop = 1;
  return NULL;
}

/* ---- 两种模型各用多少个核 ---- */
enum { WORK = 60000000 };
static void u_burn(void *a) {
  (void)a;
  volatile long c = 0;
  for (long i = 0; i < WORK; i++) c++;
  co_exit();
}

static void *k_burn(void *a) {
  (void)a;
  volatile long c = 0;
  for (long i = 0; i < WORK; i++) c++;
  return NULL;
}

/* ---- Linux 把进程和线程都做成任务，共享什么由克隆标志决定 ---- */
static int gshared;                          /* 由被克隆出来的那一方改写 */
struct Seen { pid_t pid, tid; int newfd, done, release; };
static struct Seen *seen;

static int clone_probe(void *a) {
  (void)a;
  gshared = 42;                              /* 共享地址空间时，这一笔父方看得见 */
  seen->pid = getpid();
  seen->tid = (pid_t)syscall(SYS_gettid);
  seen->newfd = open("/dev/null", O_RDONLY);  /* 共享描述符表时，父方也能用这个号 */
  __atomic_store_n(&seen->done, 1, __ATOMIC_RELEASE);
  double t = now();                          /* 先别退出，好让父方数一数 /proc/self/task */
  while (!__atomic_load_n(&seen->release, __ATOMIC_ACQUIRE) && now() - t < 2.0) usleep(200);
  syscall(SYS_exit, 0);                      /* 只结束本任务，不惊动同组的别人 */
  return 0;
}

static long task_dirs(void) {                /* /proc/self/task 下有几个目录项 */
  DIR *d = opendir("/proc/self/task");
  long n = 0;
  struct dirent *e;
  while ((e = readdir(d))) if (e->d_name[0] != '.') n++;
  closedir(d);
  return n;
}

static void clone_demo(const char *kind) {
  seen = mmap(NULL, 4096, PROT_READ | PROT_WRITE, MAP_SHARED | MAP_ANONYMOUS, -1, 0);
  char *stk = mmap(NULL, 1 << 20, PROT_READ | PROT_WRITE,
                   MAP_PRIVATE | MAP_ANONYMOUS | MAP_STACK, -1, 0);
  int flags = 0;
  if (!strcmp(kind, "thread"))               /* 创建一条线程至少要共享这几样 */
    flags = CLONE_VM | CLONE_FS | CLONE_FILES | CLONE_SIGHAND | CLONE_THREAD | CLONE_SYSVSEM;
  else if (!strcmp(kind, "vm")) flags = CLONE_VM | SIGCHLD;
  gshared = 0;
  pid_t r = clone(clone_probe, stk + (1 << 20), flags, NULL);
  if (r < 0) exit(2);
  double t = now();
  while (!__atomic_load_n(&seen->done, __ATOMIC_ACQUIRE) && now() - t < 2.0) usleep(200);
  long tasks = task_dirs();
  char b;
  int fd_shared = read(seen->newfd, &b, 1) >= 0;   /* 子方开的那个号，父方用得上吗 */
  __atomic_store_n(&seen->release, 1, __ATOMIC_RELEASE);
  if (!(flags & CLONE_THREAD)) waitpid(r, NULL, __WALL);
  printf("mode=clone kind=%s same_pid=%d tid_differs=%d parent_sees_write=%d fd_shared=%d"
         " tasks=%ld\n", kind, seen->pid == getpid(), seen->tid != (pid_t)syscall(SYS_gettid),
         gshared == 42, fd_shared, tasks);
}

int main(int argc, char **argv) {
  const char *mode = argc > 1 ? argv[1] : "block";
  int user = argc > 2 && !strcmp(argv[2], "user");
  pthread_t th[NW + 1];
  if (pipe(bp)) return 2;

  if (!strcmp(mode, "block")) {
    pin(0);                                  /* 全绑在一个核上，省得并行把现象盖住 */
    pthread_t fd_th;
    pthread_create(&fd_th, NULL, feeder, NULL);
    if (user) {
      for (long k = 0; k < NW; k++) co_create(u_worker, (void *)k);
      co_create(u_blocker, NULL);
      co_run();
    } else {
      for (long k = 0; k < NW; k++) pthread_create(&th[k], NULL, k_worker, (void *)k);
      pthread_create(&th[NW], NULL, k_blocker, NULL);
      for (int k = 0; k <= NW; k++) pthread_join(th[k], NULL);
    }
    pthread_join(fd_th, NULL);
    printf("mode=block model=%s blocked_ms=%.0f during=%ld after_50ms=%ld\n",
           user ? "many-to-one" : "one-to-one", blocked_ms, during, after);
  } else if (!strcmp(mode, "par")) {
    double best = 1e30;
    for (int r = 0; r < 5; r++) {            /* 多轮取最快的一轮 */
      double t = now();
      if (user) {
        for (int k = 0; k < 4; k++) co_create(u_burn, NULL);
        co_run();
      } else {
        for (int k = 0; k < 4; k++) pthread_create(&th[k], NULL, k_burn, NULL);
        for (int k = 0; k < 4; k++) pthread_join(th[k], NULL);
      }
      double el = (now() - t) * 1e3;
      if (el < best) best = el;
    }
    printf("mode=par model=%s flows=4 wall_ms=%.0f\n",
           user ? "many-to-one" : "one-to-one", best);
  } else if (!strcmp(mode, "clone")) {
    clone_demo(argc > 2 ? argv[2] : "thread");
  } else return 1;
  return 0;
}
