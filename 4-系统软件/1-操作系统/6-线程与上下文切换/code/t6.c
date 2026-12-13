/* 第 6 步：代价的另一面。线程多到一定程度之后吞吐不升反降；栈的占用也要算进来。
   用法：t6 knee <n> | t6 stack <n> <kib> */
#include "common.h"
#include <pthread.h>
#include <sys/resource.h>

enum { LINE = 64, NMAX = 1024 };
typedef union { size_t next; char pad[LINE]; } Node;

static size_t nodes;
static double run_secs = 0.3;
static volatile int go;
static long steps[NMAX];
static Node *ring[NMAX];

static void make_ring(Node *a, size_t n) {   /* 与第 4 步、3.3.1 用的是同一种随机环 */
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

/* 每条线程在自己的环上走，各不相干，唯一共享的是处理器与缓存 */
static void *chase(void *a) {
  long me = (long)a;
  Node *r = ring[me];
  size_t p = 0;
  long k = 0;
  while (!go) sched_yield();
  double t = now();
  while (now() - t < run_secs)
    for (int i = 0; i < 256; i++) { p = r[p].next; k++; }
  steps[me] = k + (p == (size_t)-1);
  return NULL;
}

static volatile int parking = 1;
static void *parked(void *a) {
  (void)a;
  while (parking) usleep(2000);
  return NULL;
}

int main(int argc, char **argv) {
  const char *mode = argc > 1 ? argv[1] : "knee";
  if (!strcmp(mode, "knee")) {
    int n = argc > 2 ? atoi(argv[2]) : 4;
    size_t kib = argc > 3 ? (size_t)atol(argv[3]) : 256;
    nodes = kib * 1024 / LINE;
    srandom(12345);
    pthread_t th[NMAX];
    double best = 0;
    long bsw = 0;
    for (int r = 0; r < 5; r++) {            /* 多轮取最好的一轮 */
      struct rusage u0, u1;
      getrusage(RUSAGE_SELF, &u0);
      go = 0;
      for (long i = 0; i < n; i++) {
        ring[i] = aligned_alloc(LINE, nodes * sizeof(Node));
        make_ring(ring[i], nodes);
        pthread_create(&th[i], NULL, chase, (void *)i);
      }
      double t0 = now();
      go = 1;
      long tot = 0;
      for (int i = 0; i < n; i++) pthread_join(th[i], NULL);
      double el = now() - t0;
      for (int i = 0; i < n; i++) { tot += steps[i]; free(ring[i]); }
      getrusage(RUSAGE_SELF, &u1);
      double mps = tot / el / 1e6;
      if (mps > best) {
        best = mps;
        bsw = (u1.ru_nvcsw - u0.ru_nvcsw) + (u1.ru_nivcsw - u0.ru_nivcsw);
      }
    }
    printf("mode=knee threads=%d wss_kib=%zu total_kib=%zu msteps_per_s=%.1f switches=%ld\n",
           n, kib, kib * (size_t)n, best, bsw);
  } else if (!strcmp(mode, "stack")) {
    int n = argc > 2 ? atoi(argv[2]) : 500;
    size_t kib = argc > 3 ? (size_t)atol(argv[3]) : 0;
    pthread_attr_t at;
    pthread_attr_init(&at);
    size_t dflt = 0, guard = 0;
    pthread_attr_getstacksize(&at, &dflt);
    pthread_attr_getguardsize(&at, &guard);  /* 栈末尾还要加一个保护页 */
    if (kib) pthread_attr_setstacksize(&at, kib * 1024);
    long vm0 = status_field("VmSize:"), rss0 = status_field("VmRSS:");
    pthread_t *th = malloc(n * sizeof *th);
    int made = 0;
    for (int i = 0; i < n; i++)
      if (pthread_create(&th[i], &at, parked, NULL) == 0) made++; else break;
    long vm1 = status_field("VmSize:"), rss1 = status_field("VmRSS:"),
         live = status_field("Threads:");
    parking = 0;
    for (int i = 0; i < made; i++) pthread_join(th[i], NULL);
    printf("mode=stack asked=%d made=%d live=%ld stack_kib=%zu guard_kib=%zu"
           " vm_grow_kib=%ld rss_grow_kib=%ld vm_per_thread_kib=%ld rss_per_thread_kib=%ld\n",
           n, made, live, kib ? kib : dflt / 1024, guard / 1024, vm1 - vm0, rss1 - rss0,
           (vm1 - vm0) / made, (rss1 - rss0) / made);
  } else return 1;
  return 0;
}
