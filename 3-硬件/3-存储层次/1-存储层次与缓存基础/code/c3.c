#include <stdio.h>
#include "sim.h"

enum { MEM_TIME = 100, HIT_TIME = 4 };
enum { BLOCK_BITS = 6, INDEX_BITS = 7, WAYS = 4 };
enum { SETS = 1 << INDEX_BITS };

typedef struct { int valid; uint32_t tag; uint64_t used; } Line;   // used 记录最近一次访问的时刻
static Line lines[SETS][WAYS];
static uint64_t now;                           // 每次访存加 1 的计数器，充当时钟
static long hits, misses, cycles;

void cache_access(int is_write, uint32_t addr) {
  (void)is_write;
  uint32_t index = (addr >> BLOCK_BITS) & (SETS - 1);
  uint32_t tag = addr >> (BLOCK_BITS + INDEX_BITS);
  now++;
  Line *victim = &lines[index][0];
  for (int w = 0; w < WAYS; w++) {
    Line *l = &lines[index][w];
    if (l->valid && l->tag == tag) {
      hits++;
      l->used = now;                           // 命中时更新最近使用时刻
      cycles += HIT_TIME;
      return;
    }
    if (l->used < victim->used) victim = l;    // 空行的 used 为 0，所以总是先被选中
  }
  misses++;
  victim->valid = 1;
  victim->tag = tag;
  victim->used = now;
  cycles += HIT_TIME + MEM_TIME;
}

void report(void) {
  printf("accesses=%ld hits=%ld misses=%ld hit_rate=%.4f cycles=%ld\n",
         hits + misses, hits, misses, (double)hits / (hits + misses), cycles);
}
