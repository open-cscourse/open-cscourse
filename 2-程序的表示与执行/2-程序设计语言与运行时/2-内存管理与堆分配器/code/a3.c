/* 第 3 步：分离适配。空闲块按大小分到若干个桶里，每个桶一条显式链表。不超过 512 字节的
   小块每 16 字节一个桶，桶里的块大小完全相同，取一块不必比较也不必分割；更大的块按 2 的幂
   分桶，在桶内做首次适配。于是小请求的快路径只有几条指令，大请求才走查找。 */
#include "heap.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef uint64_t word_t;
#define WSIZE     8
#define MIN_BLOCK 32
#define CHUNK     (1 << 12)
#define SMALL_MAX 512               /* 到这个大小为止按精确大小分桶 */
#define NSMALL    ((SMALL_MAX - MIN_BLOCK) / ALIGNMENT + 1)   /* 31 个精确大小的桶 */
#define NCLASS    (NSMALL + 8)      /* 其余 8 个桶按 2 的幂划分，最后一个没有上限 */

typedef struct block { word_t header; unsigned char payload[]; } block_t;
typedef struct links { block_t *next, *prev; } links_t;

static block_t *heap_start;
static block_t *bin[NCLASS];
static long fast_hit, slow_hit;     /* 小请求在精确桶里一次取到，与需要分割的次数 */
static int look = 1;                /* 桶内再多看几个块，取剩余最少的那个 */

static size_t round_up(size_t n, size_t m) { return m * ((n + m - 1) / m); }
static word_t pack(size_t size, int alloc) { return size | (word_t)alloc; }
static size_t size_of(word_t w) { return w & ~(word_t)0xF; }
static int    alloc_of(word_t w) { return (int)(w & 1); }
static size_t get_size(block_t *b) { return size_of(b->header); }
static int    get_alloc(block_t *b) { return alloc_of(b->header); }
static block_t *to_block(void *bp) { return (block_t *)((unsigned char *)bp - WSIZE); }
static word_t *footer(block_t *b) { return (word_t *)(b->payload + get_size(b) - 2 * WSIZE); }
static block_t *next_block(block_t *b) { return (block_t *)((unsigned char *)b + get_size(b)); }
static word_t *prev_footer(block_t *b) { return &b->header - 1; }
static block_t *prev_block(block_t *b) {
  return (block_t *)((unsigned char *)b - size_of(*prev_footer(b)));
}
static void write_block(block_t *b, size_t size, int alloc) {
  b->header = pack(size, alloc);
  *footer(b) = pack(size, alloc);
}
static links_t *links(block_t *b) { return (links_t *)b->payload; }

/* 块大小到桶号：小块按 16 字节一档精确分，大块每翻一倍一档。 */
static int size_class(size_t size) {
  if (size <= SMALL_MAX) return (int)((size - MIN_BLOCK) / ALIGNMENT);
  int c = NSMALL;
  for (size_t limit = 2 * SMALL_MAX; c < NCLASS - 1 && size > limit; limit *= 2) c++;
  return c;
}

static void list_insert(block_t *b) {
  int c = size_class(get_size(b));
  links(b)->prev = NULL;
  links(b)->next = bin[c];
  if (bin[c]) links(bin[c])->prev = b;
  bin[c] = b;
}

static void list_remove(block_t *b) {
  int c = size_class(get_size(b));            /* 按块当前的大小找它所在的桶 */
  block_t *p = links(b)->prev, *n = links(b)->next;
  if (p) links(p)->next = n; else bin[c] = n;
  if (n) links(n)->prev = p;
}

static block_t *coalesce(block_t *b) {
  block_t *next = next_block(b);
  size_t size = get_size(b);
  if (!get_alloc(next)) { list_remove(next); size += get_size(next); }
  if (!alloc_of(*prev_footer(b))) {
    block_t *prev = prev_block(b);
    list_remove(prev);
    size += get_size(prev);
    b = prev;
  }
  write_block(b, size, 0);
  list_insert(b);
  return b;
}

static block_t *extend_heap(size_t size) {
  void *bp = heap_sbrk(size);
  if (bp == (void *)-1) return NULL;
  block_t *b = to_block(bp);
  write_block(b, size, 0);
  next_block(b)->header = pack(0, 1);
  return coalesce(b);
}

int al_init(void) {
  word_t *start = heap_sbrk(2 * WSIZE);
  if (start == (void *)-1) return -1;
  start[0] = pack(0, 1);
  start[1] = pack(0, 1);
  heap_start = (block_t *)&start[1];
  memset(bin, 0, sizeof bin);
  return extend_heap(CHUNK) ? 0 : -1;
}

/* 快路径：请求的大小正好有一个桶，桶非空就取表头，取到的块一定不多不少。 */
static block_t *find_fit(size_t asize) {
  int c = size_class(asize);
  if (asize <= SMALL_MAX && bin[c] != NULL) { fast_hit++; return bin[c]; }
  for (; c < NCLASS; c++) {
    block_t *best = NULL;
    int seen = 0;
    for (block_t *b = bin[c]; b != NULL && seen < look; b = links(b)->next) {
      al_probes++;
      if (asize > get_size(b)) continue;
      if (best == NULL || get_size(b) < get_size(best)) best = b;
      seen++;                                 /* 只数放得下的那些 */
    }
    if (best != NULL) { slow_hit++; return best; }
  }
  return NULL;
}

static void place(block_t *b, size_t asize) {
  size_t csize = get_size(b);
  list_remove(b);
  if (csize - asize >= MIN_BLOCK) {
    write_block(b, asize, 1);
    write_block(next_block(b), csize - asize, 0);
    list_insert(next_block(b));
  } else {
    write_block(b, csize, 1);
  }
}

void *al_malloc(size_t n) {
  size_t asize = round_up(n + 2 * WSIZE, ALIGNMENT);
  if (asize < MIN_BLOCK) asize = MIN_BLOCK;
  block_t *b = find_fit(asize);
  if (b == NULL) {
    b = extend_heap(asize > CHUNK ? asize : CHUNK);
    if (b == NULL) return NULL;
  }
  place(b, asize);
  return b->payload;
}

void al_free(void *p) {
  block_t *b = to_block(p);
  write_block(b, get_size(b), 0);
  coalesce(b);
}

size_t al_block_bytes(const void *p, size_t req) {
  (void)req;
  return size_of(((const word_t *)p)[-1]);
}

const size_t al_tag = 16;

void al_config(int argc, char **argv) {
  if (argc > 1) look = atoi(argv[1]);
  if (look < 1) look = 1;
}

void al_report(void) {
  printf(" alloc=segregated bins=%d small=%d look=%d fast=%ld slow=%ld",
         NCLASS, NSMALL, look, fast_hit, slow_hit);
}
