/* 第 6 步：锁粒度。同一张哈希表，一把大锁与若干把分片锁的吞吐对照。
   用法：./m6 <分片数> <线程数> <毫秒数>   分片数为 1 时就是一把大锁 */
#include "bench.h"

enum { BUCKETS = 4096, SHARDS = 64 };

typedef struct item { struct item *next; long key; } item_t;
static item_t *table[BUCKETS];
static struct { _Alignas(LINE) pthread_mutex_t m; } locks[SHARDS];
static int shards = 1, nth = 4, ms = 300;
static atomic_int stop;
static long got[MAXT];
static pthread_barrier_t gate;
static item_t pool[MAXT][40000];
static long used[MAXT];

static int bucket_of(long k) { return (int)((unsigned long)k * 2654435761u % BUCKETS); }
static pthread_mutex_t *lock_of(int b) { return &locks[b % shards].m; }

static void *worker(void *a) {
  long id = (long)a;
  unsigned seed = 2463534242u + (unsigned)id;
  pin((int)id);
  pthread_barrier_wait(&gate);
  while (!atomic_load_explicit(&stop, memory_order_relaxed))
    for (int k = 0; k < 16; k++) {
      seed ^= seed << 13; seed ^= seed >> 17; seed ^= seed << 5;
      long key = seed % 20000;
      int b = bucket_of(key);
      pthread_mutex_t *m = lock_of(b);
      pthread_mutex_lock(&m[0]);
      item_t *p = table[b];
      while (p && p->key != key) p = p->next;  /* 查找：走一遍这条桶链 */
      if (!p && used[id] < 40000) {            /* 没找到就插进去 */
        item_t *n = &pool[id][used[id]++];
        n->key = key; n->next = table[b]; table[b] = n;
      }
      pthread_mutex_unlock(&m[0]);
      got[id]++;
    }
  return NULL;
}

int main(int argc, char **argv) {
  if (argc > 1) shards = atoi(argv[1]);
  if (argc > 2) nth = atoi(argv[2]);
  if (argc > 3) ms = atoi(argv[3]);
  if (shards < 1) shards = 1;
  if (shards > SHARDS) shards = SHARDS;
  for (int i = 0; i < shards; i++) pthread_mutex_init(&locks[i].m, NULL);
  pthread_t t[MAXT];
  pthread_barrier_init(&gate, NULL, nth + 1);
  for (long i = 0; i < nth; i++) pthread_create(&t[i], NULL, worker, (void *)i);
  pthread_barrier_wait(&gate);
  double w0 = wall_us();
  nap_us((long)ms * 1000);
  atomic_store(&stop, 1);
  for (int i = 0; i < nth; i++) pthread_join(t[i], NULL);
  double w1 = wall_us();
  long ops = 0, items = 0;
  for (int i = 0; i < nth; i++) ops += got[i];
  for (int i = 0; i < nth; i++) items += used[i];
  printf("shards=%d nth=%d ops=%ld items=%ld Mops=%.2f\n",
         shards, nth, ops, items, (double)ops / (w1 - w0));
  return 0;
}
