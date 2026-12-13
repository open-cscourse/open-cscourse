/* 第 4 步：在第 1 步那块堆上做自动回收。堆的格式一字未改，仍是带头部、脚部的隐式链表，
   只是头部多用了一位当标记位，于是清除阶段正好就是第 1 步的那趟遍历。
   用法：a4 mark <树的层数> <堆的上限 MiB> <轮数>，或者 a4 rc <环上的节点数>。 */
#define _POSIX_C_SOURCE 200809L
#include "heap.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef uint64_t word_t;
#define WSIZE     8
#define MIN_BLOCK 32
#define CHUNK     (1 << 16)
#define ALLOC     0x1
#define MARK      0x2               /* 头部空出来的第 1 位用作标记位 */

typedef struct block { word_t header; unsigned char payload[]; } block_t;

/* 堆上的对象：回收器不猜哪个字是指针，由对象自己说明前 nref 个槽是指针。 */
typedef struct obj { long rc; long nref; struct obj *ref[]; } obj_t;

static block_t *heap_start, *rover;          /* rover 是下次适配停下的位置 */
static long n_live, n_alloc;

static size_t round_up(size_t n, size_t m) { return m * ((n + m - 1) / m); }
static size_t size_of(word_t w) { return w & ~(word_t)0xF; }
static int    alloc_of(word_t w) { return (int)(w & ALLOC); }
static size_t get_size(block_t *b) { return size_of(b->header); }
static int    get_alloc(block_t *b) { return alloc_of(b->header); }
static int    is_marked(block_t *b) { return (int)(b->header & MARK); }
static void   set_mark(block_t *b) { b->header |= MARK; }
static void   clear_mark(block_t *b) { b->header &= ~(word_t)MARK; }
static block_t *to_block(void *bp) { return (block_t *)((unsigned char *)bp - WSIZE); }
static word_t *footer(block_t *b) { return (word_t *)(b->payload + get_size(b) - 2 * WSIZE); }
static block_t *next_block(block_t *b) { return (block_t *)((unsigned char *)b + get_size(b)); }
static word_t *prev_footer(block_t *b) { return &b->header - 1; }
static block_t *prev_block(block_t *b) {
  return (block_t *)((unsigned char *)b - size_of(*prev_footer(b)));
}
static void write_block(block_t *b, size_t size, int alloc) {
  b->header = size | (word_t)alloc;          /* 重写头部的同时，标记位被清掉 */
  *footer(b) = size | (word_t)alloc;
}

static block_t *coalesce(block_t *b) {
  block_t *next = next_block(b);
  size_t size = get_size(b);
  if (!get_alloc(next)) size += get_size(next);
  if (!alloc_of(*prev_footer(b))) { b = prev_block(b); size += get_size(b); }
  write_block(b, size, 0);
  if (rover > b && (unsigned char *)rover < (unsigned char *)b + size)
    rover = b;                                 /* 合并会吞掉 rover 指着的那个头部，得挪回来 */
  return b;
}

static block_t *extend_heap(size_t size) {
  void *bp = heap_sbrk(size);
  if (bp == (void *)-1) return NULL;
  block_t *b = to_block(bp);
  write_block(b, size, 0);
  next_block(b)->header = ALLOC;
  return coalesce(b);
}

/* 下次适配：从上一次停下的地方接着找，绕回开头为止。回收之后空闲块连成一长片，
   这样分配的代价几乎是常数，否则每次都从堆头重走一遍已分配的块会慢到不能用。 */
static block_t *find_fit(size_t asize) {
  for (int lap = 0; lap < 2; lap++) {
    for (block_t *b = rover; get_size(b) > 0; b = next_block(b)) {
      al_probes++;
      if (!get_alloc(b) && asize <= get_size(b)) { rover = b; return b; }
    }
    rover = heap_start;
  }
  return NULL;
}

static void place(block_t *b, size_t asize) {
  size_t csize = get_size(b);
  if (csize - asize >= MIN_BLOCK) {
    write_block(b, asize, ALLOC);
    write_block(next_block(b), csize - asize, 0);
  } else {
    write_block(b, csize, ALLOC);
  }
}

/* 根集合由程序显式注册：每个根是一个存放对象指针的槽的地址。 */
#define NROOT 256
static obj_t **root[NROOT];
static int nroot;
static void gc_root(obj_t **slot) { root[nroot++] = slot; }

static obj_t **mstack;                       /* 标记用的显式栈，不用递归，长链表也压不垮它 */
static long mcap, mtop;

static void mark_push(obj_t *o) {
  if (o == NULL) return;
  block_t *b = to_block(o);
  if (is_marked(b)) return;                  /* 已经标过，环和共享子图都只走一遍 */
  set_mark(b);
  mstack[mtop++] = o;
}

static long mark(void) {
  long n = 0;
  for (int i = 0; i < nroot; i++) mark_push(*root[i]);
  while (mtop > 0) {
    obj_t *o = mstack[--mtop];
    n++;
    for (long k = 0; k < o->nref; k++) mark_push(o->ref[k]);
  }
  return n;
}

/* 清除阶段就是第 1 步的那趟隐式链表遍历：标过的清掉标记，没标过的已分配块就地释放。 */
static long sweep(void) {
  long freed = 0;
  block_t *b = heap_start;
  while (get_size(b) > 0) {
    if (is_marked(b)) { clear_mark(b); b = next_block(b); }
    else if (get_alloc(b)) {
      freed += (long)get_size(b);
      write_block(b, get_size(b), 0);
      b = next_block(coalesce(b));           /* 从合并后的块往后跳，正好跳过整个合并区域 */
    } else b = next_block(b);
  }
  return freed;
}

static long n_gc, mark_ns, sweep_ns, max_pause, last_live, last_freed;

static void collect(void) {
  long t0 = now_ns();
  last_live = mark();
  long t1 = now_ns();
  last_freed = sweep();
  long t2 = now_ns();
  n_gc++;
  mark_ns += t1 - t0;
  sweep_ns += t2 - t1;
  if (t2 - t0 > max_pause) max_pause = t2 - t0;
  n_live = last_live;
  rover = heap_start;                            /* 回收之后从头开始用这片空闲空间 */
}

static size_t cap_bytes = 16UL << 20;

static obj_t *gc_alloc(long nref) {
  size_t asize = round_up(sizeof(obj_t) + (size_t)nref * sizeof(obj_t *) + 2 * WSIZE,
                          ALIGNMENT);
  block_t *b = find_fit(asize);
  if (b == NULL && heap_used() + CHUNK > cap_bytes) { collect(); b = find_fit(asize); }
  if (b == NULL) {
    b = extend_heap(asize > CHUNK ? asize : CHUNK);
    if (b == NULL) return NULL;
  }
  place(b, asize);
  n_alloc++;
  obj_t *o = (obj_t *)b->payload;
  o->rc = 0;
  o->nref = nref;
  for (long k = 0; k < nref; k++) o->ref[k] = NULL;
  return o;
}

static int al_init_heap(void) {
  word_t *start = heap_sbrk(2 * WSIZE);
  if (start == (void *)-1) return -1;
  start[0] = ALLOC;
  start[1] = ALLOC;
  heap_start = rover = (block_t *)&start[1];
  return extend_heap(CHUNK) ? 0 : -1;
}

/* 负载：若干个槽各挂一棵满二叉树，每一轮丢掉一棵、重建一棵，存活集的大小因此是定的。 */
#define NSLOT 64
static obj_t *slot[NSLOT];

static obj_t *build(int depth) {
  obj_t *o = gc_alloc(depth > 1 ? 2 : 0);
  if (o == NULL) { fprintf(stderr, "堆不够用\n"); exit(1); }
  if (depth > 1) {
    o->ref[0] = build(depth - 1);
    o->ref[1] = build(depth - 1);
  }
  return o;
}

/* 引用计数：每次复制指针给目标加一，每次放弃引用减一，减到零立刻释放并递归减它的孩子。 */
static void rc_incref(obj_t *o) { if (o != NULL) o->rc++; }

static void rc_decref(obj_t *o) {
  if (o == NULL || --o->rc > 0) return;
  for (long k = 0; k < o->nref; k++) rc_decref(o->ref[k]);
  block_t *b = to_block(o);
  write_block(b, get_size(b), 0);
  coalesce(b);
  n_live--;
}

int main(int argc, char **argv) {
  const char *mode = argc > 1 ? argv[1] : "mark";
  heap_init();
  if (al_init_heap() != 0) return 1;
  mcap = 4L << 20;
  mstack = malloc((size_t)mcap * sizeof *mstack);

  if (strcmp(mode, "mark") == 0) {
    int depth = argc > 2 ? atoi(argv[2]) : 10;
    long iters = argc > 4 ? atol(argv[4]) : 2000;
    if (argc > 3) cap_bytes = (size_t)atol(argv[3]) << 20;
    for (int i = 0; i < NSLOT; i++) gc_root(&slot[i]);
    for (long i = 0; i < iters; i++) slot[i % NSLOT] = build(depth);
    collect();                                   /* 末尾再回收一次，报告稳定的存活集 */
    printf("mode=mark depth=%d cap=%zu iters=%ld alloc=%ld gc=%ld live=%ld",
           depth, cap_bytes, iters, n_alloc, n_gc, last_live);
    printf(" heap=%zu live_ratio=%.3f freed_last=%ld", heap_used(),
           (double)last_live * 48.0 / (double)heap_used(), last_freed);
    printf(" mark_us=%.0f sweep_us=%.0f pause_us=%.1f probes=%ld\n",
           (double)mark_ns / 1000.0, (double)sweep_ns / 1000.0,
           (double)max_pause / 1000.0, al_probes);
  } else {
    long k = argc > 2 ? atol(argv[2]) : 1000;
    size_t before = heap_used();
    obj_t *head = gc_alloc(1);                   /* 先做一条链，看引用计数正常回收 */
    rc_incref(head);
    obj_t *p = head;
    for (long i = 1; i < k; i++) { p->ref[0] = gc_alloc(1); rc_incref(p->ref[0]); p = p->ref[0]; }
    n_live = k;
    rc_decref(head);
    long chain_live = n_live;
    head = gc_alloc(1);                          /* 再做一个环，最后一个节点指回头节点 */
    rc_incref(head);
    p = head;
    for (long i = 1; i < k; i++) { p->ref[0] = gc_alloc(1); rc_incref(p->ref[0]); p = p->ref[0]; }
    p->ref[0] = head;
    rc_incref(head);                             /* 环上的这条边让头节点的计数变成 2 */
    n_live = k;
    rc_decref(head);                             /* 外界的最后一个引用也放弃了 */
    long cycle_live = n_live;
    nroot = 0;                                   /* 根集合为空，环上的节点全都不可达 */
    collect();
    printf("mode=rc nodes=%ld chain_live=%ld cycle_live=%ld leaked=%ld",
           k, chain_live, cycle_live, cycle_live * 48);
    printf(" gc_live=%ld gc_freed=%ld heap=%zu\n",
           last_live, last_freed, heap_used() - before);
  }
  return 0;
}
