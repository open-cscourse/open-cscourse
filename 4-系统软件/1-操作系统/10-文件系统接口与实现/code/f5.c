// 第 5 步：在块读写下面垫一层缓冲区缓存，再看多个操作并发时为什么必须对位图加锁。
// 用法：f5 <镜像文件> <缓存块数> <wb 写回 | wt 直写>
#include "mfs.h"
#include <pthread.h>

enum { NBUF_MAX = 512, NTHREAD = 4, PERTHREAD = 200 };

static struct super sb;

// 一个缓存块记着它装的是哪个磁盘块，以及这份副本有没有被改过。
struct buf {
  uint32_t blockno;
  int valid, dirty;
  long used;                       // 最近一次被用到的时刻，用来做最近最少使用替换
  uint8_t data[BSIZE];
};

static struct buf cache[NBUF_MAX];
static int nbuf = 32, writeback = 1;
static long clock_, hits, misses, evict_writes;

// 在缓存里找这个块。命中就直接返回，不碰“磁盘”；未命中就挑一个最久没用过的块腾出来，
// 腾走的那一块如果是脏的，必须先写回去，否则改动就丢了。
static struct buf *bget(uint32_t b) {
  for (int i = 0; i < nbuf; i++)
    if (cache[i].valid && cache[i].blockno == b) {
      cache[i].used = ++clock_;
      hits++;
      return &cache[i];
    }
  misses++;
  int victim = 0;
  for (int i = 0; i < nbuf; i++) {
    if (!cache[i].valid) { victim = i; break; }
    if (cache[i].used < cache[victim].used) victim = i;
  }
  struct buf *v = &cache[victim];
  if (v->valid && v->dirty) {
    dwrite(v->blockno, v->data);
    evict_writes++;
  }
  v->blockno = b;
  v->valid = 1;
  v->dirty = 0;
  v->used = ++clock_;
  return v;
}

// 读一个块：缓存里没有才去“磁盘”上取。
static void cread(uint32_t b, void *dst) {
  long m = misses;
  struct buf *p = bget(b);
  if (m != misses) dread(b, p->data);       // 这一次是未命中，必须真的读磁盘
  memcpy(dst, p->data, BSIZE);
}

// 写一个块：写回模式只把缓存里的副本改脏，直写模式立刻把它送到“磁盘”上。
static void cwrite(uint32_t b, const void *src) {
  long m = misses;
  struct buf *p = bget(b);
  if (m != misses && !writeback) dread(b, p->data);
  memcpy(p->data, src, BSIZE);
  if (writeback) {
    p->dirty = 1;
  } else {
    dwrite(b, p->data);
  }
}

static void flush(void) {                   // 卸载或者定期回写时，把所有脏块送出去
  for (int i = 0; i < nbuf; i++)
    if (cache[i].valid && cache[i].dirty) {
      dwrite(cache[i].blockno, cache[i].data);
      cache[i].dirty = 0;
    }
}

static void reset(void) {
  memset(cache, 0, sizeof cache);
  clock_ = hits = misses = evict_writes = 0;
  io.nread = io.nwrite = 0;
}

// 不加锁的位图分配：读出位图、找一位、置位、写回。两个线程在读和写之间交错，
// 就会各自看见同一位还空着，于是把同一个块分给两个文件。
static uint8_t shared[BSIZE];
static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
static int uselock;
static uint32_t grabbed[NTHREAD * PERTHREAD];
static int ngrab;
static pthread_mutex_t reclock = PTHREAD_MUTEX_INITIALIZER;

static void *allocator(void *arg) {
  (void)arg;
  for (int k = 0; k < PERTHREAD; k++) {
    if (uselock) pthread_mutex_lock(&lock);
    uint8_t snap[BSIZE];
    memcpy(snap, shared, sizeof snap);                 // 相当于把位图块读进缓冲区
    uint32_t pick = 0;
    for (uint32_t b = 11; b < NBLOCK; b++)
      if (!bit_get(snap, b)) { pick = b; break; }
    sched_yield();                                     // 读到写之间总有一段空隙
    if (pick) {
      bit_set(snap, pick);
      memcpy(shared, snap, sizeof snap);               // 相当于把改过的位图块写回去
    }
    if (uselock) pthread_mutex_unlock(&lock);
    if (pick) {
      pthread_mutex_lock(&reclock);
      grabbed[ngrab++] = pick;
      pthread_mutex_unlock(&reclock);
    }
  }
  return NULL;
}

// 跑一轮分配，数一数有多少个块被分给了不止一个线程。
static int race(int withlock) {
  memset(shared, 0, sizeof shared);
  for (uint32_t b = 0; b < 11; b++) bit_set(shared, b);
  ngrab = 0;
  uselock = withlock;
  pthread_t t[NTHREAD];
  for (int i = 0; i < NTHREAD; i++) pthread_create(&t[i], NULL, allocator, NULL);
  for (int i = 0; i < NTHREAD; i++) pthread_join(t[i], NULL);
  static uint8_t seen[NBLOCK];
  memset(seen, 0, sizeof seen);
  int dup = 0;
  for (int i = 0; i < ngrab; i++)
    if (seen[grabbed[i]]++) dup++;
  return dup;
}

int main(int argc, char **argv) {
  const char *path = argc > 1 ? argv[1] : "fs.img";
  nbuf = argc > 2 ? atoi(argv[2]) : 32;
  writeback = !(argc > 3 && strcmp(argv[3], "wt") == 0);
  if (nbuf > NBUF_MAX) nbuf = NBUF_MAX;
  img_open(path, 1);
  uint8_t z[BSIZE];
  memset(z, 0, sizeof z);
  for (uint32_t b = 0; b < NBLOCK; b++) dwrite(b, z);
  sb.bmapstart = 2;
  sb.inodestart = 3;
  sb.datastart = 11;

  // 同一个块读两次，第二次不碰“磁盘”。
  reset();
  uint8_t buf[BSIZE];
  cread(100, buf);
  long after_first = io.nread;
  cread(100, buf);
  printf("reread nbuf=%d reads_after_first=%ld reads_after_second=%ld hits=%ld misses=%ld\n",
         nbuf, after_first, io.nread, hits, misses);

  // 把一个 133 块的文件从头读到尾，连读两遍。缓存装得下就第二遍一次也不碰磁盘，
  // 装不下就每一块都在被下一块挤掉之后又要重新读，命中率归零。
  reset();
  for (int pass = 0; pass < 2; pass++) {
    long before = io.nread;
    for (uint32_t i = 0; i < 133; i++) cread(sb.datastart + i, buf);
    if (pass == 0)
      printf("scan nbuf=%d pass1_reads=%ld", nbuf, io.nread - before);
    else
      printf(" pass2_reads=%ld hit_rate=%.2f\n", io.nread - before,
             (double)hits / (hits + misses));
  }

  // 往一个文件后面追加 20 个块。每次追加都要动三样东西：数据块、块位图、inode 所在的块。
  // 直写时每一样都立刻落盘，写回时位图和 inode 只在最后冲刷一次。
  reset();
  for (int i = 0; i < 20; i++) {
    cwrite(sb.datastart + 200 + (uint32_t)i, z);   // 新分到的数据块
    cwrite(sb.bmapstart, z);                       // 块位图所在的块
    cwrite(sb.inodestart, z);                      // inode 所在的块
  }
  long before_flush = io.nwrite;
  flush();
  printf("append mode=%s writes_before_flush=%ld writes_total=%ld evict_writes=%ld\n",
         writeback ? "wb" : "wt", before_flush, io.nwrite, evict_writes);

  // 并发分配：先跑不加锁的版本，直到观察到一次重复分配为止，再跑加锁的版本。
  int dup = 0, tries = 0;
  while (dup == 0 && tries < 20) { dup = race(0); tries++; }
  int locked = race(1);
  printf("race threads=%d each=%d broken=%s broken_dup=%d broken_tries=%d locked=%s locked_dup=%d\n",
         NTHREAD, PERTHREAD, dup ? "racy" : "clean", dup, tries, locked ? "racy" : "clean",
         locked);
  return 0;
}
