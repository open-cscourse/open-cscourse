#include <stdio.h>
#include "sim.h"

enum { MEM_TIME = 100, HIT_TIME = 4 };
enum { BLOCK_BITS = 6, INDEX_BITS = 7, WAYS = 4 };
enum { SETS = 1 << INDEX_BITS };

typedef struct { int valid, dirty; uint32_t tag; uint64_t used; } Line;   // dirty 表示块里的数据比主存新
static Line lines[SETS][WAYS];
static uint64_t now;
static long hits, misses, writebacks, cycles;

void cache_access(int is_write, uint32_t addr) {
  uint32_t index = (addr >> BLOCK_BITS) & (SETS - 1);
  uint32_t tag = addr >> (BLOCK_BITS + INDEX_BITS);
  now++;
  Line *victim = &lines[index][0];
  for (int w = 0; w < WAYS; w++) {
    Line *l = &lines[index][w];
    if (l->valid && l->tag == tag) {
      hits++;
      l->used = now;
      if (is_write) l->dirty = 1;              // 写命中：只改缓存里的副本
      cycles += HIT_TIME;
      return;
    }
    if (l->used < victim->used) victim = l;
  }
  misses++;
  if (victim->valid && victim->dirty) {        // 被替换的块是脏的，先写回主存
    writebacks++;
    cycles += MEM_TIME;
  }
  victim->valid = 1;                           // 写分配：写缺失也先把块取进缓存
  victim->dirty = is_write;
  victim->tag = tag;
  victim->used = now;
  cycles += HIT_TIME + MEM_TIME;
}

void report(void) {
  printf("accesses=%ld hits=%ld misses=%ld hit_rate=%.4f cycles=%ld writebacks=%ld\n",
         hits + misses, hits, misses, (double)hits / (hits + misses), cycles, writebacks);
}
