/* heap.h 里那几个设施的实现。分配序列由这里的发生器生成，不依赖任何外部的踪迹文件。 */
#define _POSIX_C_SOURCE 200809L
#include "heap.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <time.h>

static unsigned char *raw, *brk_p;
long al_probes;

void *heap_init(void) {
  raw = mmap(NULL, RAW_BYTES, PROT_READ | PROT_WRITE,
             MAP_PRIVATE | MAP_ANONYMOUS | MAP_NORESERVE, -1, 0);
  if (raw == MAP_FAILED) { perror("mmap"); exit(1); }
  brk_p = raw;
  return raw;
}

void *heap_sbrk(size_t n) {
  if ((size_t)(brk_p - raw) + n > RAW_BYTES) return (void *)-1;
  unsigned char *old = brk_p;
  brk_p += n;
  return old;
}

size_t heap_used(void) { return (size_t)(brk_p - raw); }
void  *heap_lo(void)   { return raw; }
void  *heap_hi(void)   { return brk_p; }

long now_ns(void) {
  struct timespec t;
  clock_gettime(CLOCK_MONOTONIC, &t);
  return t.tv_sec * 1000000000L + t.tv_nsec;
}

static unsigned long rs;
static unsigned long rnd(void) {            /* xorshift64：固定种子，各步得到同一组请求 */
  rs ^= rs << 13; rs ^= rs >> 7; rs ^= rs << 17;
  return rs;
}

/* 请求大小的分布照着真实程序的样子定：绝大多数是几十字节的小对象，中等大小的少一些，
   几 KiB 以上的很少。释放的对象八分之一取最近分配的那个，其余在存活的块里随机取。 */
static size_t draw_size(void) {
  unsigned long r = rnd() % 1000;
  if (r < 700) return 8 + rnd() % 56;
  if (r < 940) return 64 + rnd() % 448;
  if (r < 995) return 512 + rnd() % 3584;
  return 4096 + rnd() % 61440;
}

long seq_build(Req *out, long nops, unsigned long seed) {
  static int live[SEQ_SLOTS];               /* 存活块的 id，按加入顺序排列 */
  int nlive = 0, next_id = 0;
  long n = 0;
  rs = seed;
  for (long i = 0; i < nops; i++) {
    int grow = (i < nops * 3 / 5) ? (rnd() % 100 < 62) : (rnd() % 100 < 30);
    if (nlive == 0) grow = 1;
    if (nlive == SEQ_SLOTS) grow = 0;
    if (grow) {
      out[n].op = 0; out[n].id = next_id; out[n].size = draw_size();
      live[nlive++] = next_id++;
    } else {
      int k = (rnd() % 8 == 0) ? nlive - 1 : (int)(rnd() % (unsigned long)nlive);
      out[n].op = 1; out[n].id = live[k];
      live[k] = live[--nlive];              /* 用末尾的那个填上空出来的位置 */
    }
    n++;
  }
  for (int k = 0; k < nlive; k++) {         /* 结尾把还活着的块逐个释放，便于核对 */
    out[n].op = 1; out[n].id = live[k]; n++;
  }
  return n;
}
