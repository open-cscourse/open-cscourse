#include <stdio.h>
#include "sim.h"

enum { MEM_TIME = 100, HIT_TIME = 4 };
enum { BLOCK_BITS = 6, INDEX_BITS = 7, WAYS = 4 };   // 128 组，每组 4 路
enum { SETS = 1 << INDEX_BITS };                     // 64 字节 × 128 × 4 = 32 KiB

typedef struct { int valid; uint32_t tag; } Line;
static Line lines[SETS][WAYS];
static int next_way[SETS];                     // 每组下一个被替换的路，轮流替换
static long hits, misses, cycles;

void cache_access(int is_write, uint32_t addr) {
  (void)is_write;
  uint32_t index = (addr >> BLOCK_BITS) & (SETS - 1);
  uint32_t tag = addr >> (BLOCK_BITS + INDEX_BITS);
  for (int w = 0; w < WAYS; w++) {             // 硬件里这 4 次比较是同时进行的
    Line *l = &lines[index][w];
    if (l->valid && l->tag == tag) {
      hits++;
      cycles += HIT_TIME;
      return;
    }
  }
  misses++;
  Line *l = &lines[index][next_way[index]];
  next_way[index] = (next_way[index] + 1) % WAYS;
  l->valid = 1;
  l->tag = tag;
  cycles += HIT_TIME + MEM_TIME;
}

void report(void) {
  printf("accesses=%ld hits=%ld misses=%ld hit_rate=%.4f cycles=%ld\n",
         hits + misses, hits, misses, (double)hits / (hits + misses), cycles);
}
