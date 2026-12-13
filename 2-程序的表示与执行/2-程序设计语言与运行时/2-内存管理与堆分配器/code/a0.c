/* 第 0 步：只会往前推的分配器。向内核要来一块内存，每次分配把一个指针往前挪，
   释放什么也不做。它没有任何元数据，分配是几条指令，但释放掉的字节永不复用。 */
#include "heap.h"
#include <stdio.h>

static size_t round_up(size_t n, size_t m) { return m * ((n + m - 1) / m); }

int al_init(void) { return 0; }

void *al_malloc(size_t n) {
  void *p = heap_sbrk(round_up(n, ALIGNMENT));   /* 唯一的工作是把堆的边界往上推 */
  return p == (void *)-1 ? NULL : p;
}

void al_free(void *p) { (void)p; }               /* 不回收：这一步没有空闲块的概念 */

size_t al_block_bytes(const void *p, size_t req) { (void)p; return round_up(req, ALIGNMENT); }

const size_t al_tag = 0;                           /* 这一步的块没有任何元数据 */

void al_config(int argc, char **argv) { (void)argc; (void)argv; }

void al_report(void) { printf(" alloc=bump"); }
