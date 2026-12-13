/* 第 2 步：显式空闲链表。块的格式与上一步相同，只是空闲块的载荷区反正没人用，正好拿来存
   一对指针，把空闲块串成一条双向链表，于是查找只碰空闲块。命令行第一个参数选放置策略
   （first 首次适配 / best 最佳适配），第二个参数选合并时机（now 立即 / defer 延迟）。 */
#include "heap.h"
#include <stdio.h>
#include <string.h>

typedef uint64_t word_t;
#define WSIZE     8
#define MIN_BLOCK 32                /* 空闲块要放下头部、两个指针和脚部，正好 32 字节 */
#define CHUNK     (1 << 12)

typedef struct block { word_t header; unsigned char payload[]; } block_t;
typedef struct links { block_t *next, *prev; } links_t;

static block_t *heap_start, *free_head, *free_tail;
static int best_fit, defer;
static enum { INS_LIFO, INS_FIFO, INS_ADDR } ins;
static long nsweep, ins_probes;     /* 整堆扫描的次数，以及按地址插入时走过的表项数 */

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

/* 把 b 接在 p 之后；p 为空表示接在表头。表尾指针让先进先出也是常数时间。 */
static void list_link(block_t *b, block_t *p) {
  block_t *n = p != NULL ? links(p)->next : free_head;
  links(b)->prev = p;
  links(b)->next = n;
  if (p != NULL) links(p)->next = b; else free_head = b;
  if (n != NULL) links(n)->prev = b; else free_tail = b;
}

/* 插入策略：后进先出插在表头，先进先出插在表尾，地址有序则沿链表找到位置插进去。 */
static void list_insert(block_t *b) {
  block_t *p = NULL;
  if (ins == INS_FIFO) p = free_tail;
  else if (ins == INS_ADDR)
    for (block_t *q = free_head; q != NULL && q < b; q = links(q)->next) { p = q; ins_probes++; }
  list_link(b, p);
}

static void list_remove(block_t *b) {
  block_t *p = links(b)->prev, *n = links(b)->next;
  if (p != NULL) links(p)->next = n; else free_head = n;
  if (n != NULL) links(n)->prev = p; else free_tail = p;
}

/* 立即合并：把要被吞并的空闲邻居先从链表里摘下来，并成一块，再按新的大小插回去。 */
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

/* 延迟合并：找不到合适的块时才扫一遍整个堆，把相邻的空闲块并起来并重建链表。 */
static void sweep_coalesce(void) {
  nsweep++;
  free_head = free_tail = NULL;
  for (block_t *b = heap_start; get_size(b) > 0; b = next_block(b)) {
    if (get_alloc(b)) continue;
    size_t size = get_size(b);
    for (block_t *n = next_block(b); get_size(n) > 0 && !get_alloc(n); n = next_block(n))
      size += get_size(n);
    write_block(b, size, 0);
    list_insert(b);
  }
}

static block_t *extend_heap(size_t size) {
  void *bp = heap_sbrk(size);
  if (bp == (void *)-1) return NULL;
  block_t *b = to_block(bp);
  write_block(b, size, 0);
  next_block(b)->header = pack(0, 1);
  if (!defer) return coalesce(b);
  list_insert(b);
  return b;
}

int al_init(void) {
  word_t *start = heap_sbrk(2 * WSIZE);
  if (start == (void *)-1) return -1;
  start[0] = pack(0, 1);
  start[1] = pack(0, 1);
  heap_start = (block_t *)&start[1];
  free_head = free_tail = NULL;
  return extend_heap(CHUNK) ? 0 : -1;
}

/* 首次适配取链表上第一个放得下的块；最佳适配要走完整条链表，取剩余最少的那个。 */
static block_t *find_fit(size_t asize) {
  block_t *best = NULL;
  for (block_t *b = free_head; b != NULL; b = links(b)->next) {
    al_probes++;
    if (asize > get_size(b)) continue;
    if (!best_fit) return b;
    if (best == NULL || get_size(b) < get_size(best)) best = b;
    if (get_size(b) == asize) break;
  }
  return best;
}

static void place(block_t *b, size_t asize) {
  size_t csize = get_size(b);
  list_remove(b);
  if (csize - asize >= MIN_BLOCK) {
    write_block(b, asize, 1);
    block_t *rest = next_block(b);
    write_block(rest, csize - asize, 0);
    list_insert(rest);                       /* 分割剩下的部分按自己的大小回到链表 */
  } else {
    write_block(b, csize, 1);
  }
}

void *al_malloc(size_t n) {
  size_t asize = round_up(n + 2 * WSIZE, ALIGNMENT);
  if (asize < MIN_BLOCK) asize = MIN_BLOCK;
  block_t *b = find_fit(asize);
  if (b == NULL && defer) { sweep_coalesce(); b = find_fit(asize); }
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
  if (defer) list_insert(b); else coalesce(b);
}

size_t al_block_bytes(const void *p, size_t req) {
  (void)req;
  return size_of(((const word_t *)p)[-1]);
}

const size_t al_tag = 16;

void al_config(int argc, char **argv) {
  best_fit = argc > 1 && strcmp(argv[1], "best") == 0;
  defer = argc > 2 && strcmp(argv[2], "defer") == 0;
  ins = argc < 4 || strcmp(argv[3], "lifo") == 0 ? INS_LIFO
        : strcmp(argv[3], "fifo") == 0 ? INS_FIFO : INS_ADDR;
}

void al_report(void) {
  printf(" alloc=explicit fit=%s coalesce=%s insert=%s sweeps=%ld insert_probes=%ld",
         best_fit ? "best" : "first", defer ? "defer" : "now",
         ins == INS_LIFO ? "lifo" : ins == INS_FIFO ? "fifo" : "addr", nsweep, ins_probes);
}
