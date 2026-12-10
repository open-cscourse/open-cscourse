#include <stdio.h>
#include "sim.h"

enum { MEM_TIME = 100, HIT_TIME = 4 };         // 访问主存和访问缓存所需的周期数
enum { BLOCK_BITS = 6, INDEX_BITS = 9 };       // 块内偏移 6 位，组索引 9 位
enum { SETS = 1 << INDEX_BITS };               // 64 字节 × 512 = 32 KiB

typedef struct { int valid; uint32_t tag; } Line;
static Line lines[SETS];                       // 直接映射：每个索引只有一行
static long hits, misses, cycles;

void cache_access(int is_write, uint32_t addr) {
  (void)is_write;                              // 暂时不区分读和写
  uint32_t index = (addr >> BLOCK_BITS) & (SETS - 1);
  uint32_t tag = addr >> (BLOCK_BITS + INDEX_BITS);
  Line *l = &lines[index];
  if (l->valid && l->tag == tag) {
    hits++;
    cycles += HIT_TIME;
  } else {
    misses++;
    l->valid = 1;                              // 从主存取回整个块，替换原来的块
    l->tag = tag;
    cycles += HIT_TIME + MEM_TIME;
  }
}

void report(void) {
  printf("accesses=%ld hits=%ld misses=%ld hit_rate=%.4f cycles=%ld\n",
         hits + misses, hits, misses, (double)hits / (hits + misses), cycles);
}
