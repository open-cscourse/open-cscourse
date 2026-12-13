/* 第 1 步：隐式空闲链表。每个块的头部记下自己的字节数，最低位记它是否在用；块尾再放一份
   同样的脚部，于是从任何一个块都能退一个字读到前一个块的大小。分配用首次适配，释放时与
   物理上相邻的空闲块合并。块与块之间没有指针，“链表”只是按大小一路往后跳。 */
#include "heap.h"
#include <stdio.h>

typedef uint64_t word_t;
#define WSIZE     8                 /* 一个字，头部与脚部各占一个 */
#define MIN_BLOCK 32                /* 最小块：头部、至少 16 字节的载荷、脚部 */
#define CHUNK     (1 << 12)         /* 每次扩堆至少要这么多字节 */

typedef struct block { word_t header; unsigned char payload[]; } block_t;

static block_t *heap_start;         /* 第一个块，紧跟在序言脚部之后 */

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
  b->header = pack(size, alloc);           /* 先写头部，脚部的位置才算得出来 */
  *footer(b) = pack(size, alloc);
}

/* 释放之后按前后两个物理邻居的状态分四种情形合并，每种都是常数时间。 */
static block_t *coalesce(block_t *b) {
  block_t *next = next_block(b);
  int prev_alloc = alloc_of(*prev_footer(b)), next_alloc = get_alloc(next);
  size_t size = get_size(b);
  if (prev_alloc && next_alloc) {                      /* 情形 1：两边都在用 */
    return b;
  } else if (prev_alloc && !next_alloc) {              /* 情形 2：只与后块合并 */
    write_block(b, size + get_size(next), 0);
  } else if (!prev_alloc && next_alloc) {              /* 情形 3：只与前块合并 */
    b = prev_block(b);
    write_block(b, size + get_size(b), 0);
  } else {                                             /* 情形 4：三块并成一块 */
    size += get_size(next) + get_size(prev_block(b));
    b = prev_block(b);
    write_block(b, size, 0);
  }
  return b;
}

static block_t *extend_heap(size_t size) {
  void *bp = heap_sbrk(size);
  if (bp == (void *)-1) return NULL;
  block_t *b = to_block(bp);                 /* 旧的结尾块正好用作新块的头部 */
  write_block(b, size, 0);
  next_block(b)->header = pack(0, 1);        /* 新的结尾块落在堆顶最后一个字 */
  return coalesce(b);
}

int al_init(void) {
  word_t *start = heap_sbrk(2 * WSIZE);
  if (start == (void *)-1) return -1;
  start[0] = pack(0, 1);                     /* 序言脚部，让第一个块的前块永远是已分配的 */
  start[1] = pack(0, 1);                     /* 结尾块，只有头部，遍历见到大小 0 就停 */
  heap_start = (block_t *)&start[1];
  return extend_heap(CHUNK) ? 0 : -1;
}

static block_t *find_fit(size_t asize) {     /* 首次适配：从头走，用第一个放得下的空闲块 */
  for (block_t *b = heap_start; get_size(b) > 0; b = next_block(b)) {
    al_probes++;
    if (!get_alloc(b) && asize <= get_size(b)) return b;
  }
  return NULL;
}

static void place(block_t *b, size_t asize) {
  size_t csize = get_size(b);
  if (csize - asize >= MIN_BLOCK) {           /* 剩下的够一个最小块才分割 */
    write_block(b, asize, 1);
    write_block(next_block(b), csize - asize, 0);
  } else {
    write_block(b, csize, 1);                 /* 否则整块给出去，多出来的算内部碎片 */
  }
}

void *al_malloc(size_t n) {
  size_t asize = round_up(n + 2 * WSIZE, ALIGNMENT);   /* 加上头部和脚部再按 16 取整 */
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

const size_t al_tag = 16;                           /* 头部与脚部各一个字 */

void al_config(int argc, char **argv) { (void)argc; (void)argv; }

void al_report(void) { printf(" alloc=implicit min=%d", MIN_BLOCK); }
