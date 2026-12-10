#include <stdio.h>
#include "sim.h"

enum { MEM_TIME = 100, HIT_TIME = 4 };
enum { BLOCK_BITS = 6, INDEX_BITS = 7, WAYS = 4 };
enum { SETS = 1 << INDEX_BITS };

typedef struct { int valid, dirty; uint32_t tag; uint64_t used; } Line;   // dirty 表示块里的数据比主存新
static Line lines[SETS][WAYS];
static uint64_t now;
static long hits, misses, writebacks, cycles;

// 缺失分类所需的状态：
enum { CAPACITY = SETS * WAYS };                // 缓存能容纳的块数
static unsigned char seen[1u << (32 - BLOCK_BITS)];       // 每个块是否曾被访问过
static uint32_t fa_block[CAPACITY];             // 一个同样容量的全相联 LRU 缓存，只用来对照
static uint64_t fa_used[CAPACITY];
static long compulsory, capacity, conflict;

// 在对照用的全相联缓存里访问一次，返回是否命中
static int fully_associative(uint32_t block) {
  int victim = 0;
  for (int i = 0; i < CAPACITY; i++) {
    if (fa_used[i] && fa_block[i] == block) {
      fa_used[i] = now;
      return 1;
    }
    if (fa_used[i] < fa_used[victim]) victim = i;
  }
  fa_block[victim] = block;
  fa_used[victim] = now;
  return 0;
}

void cache_access(int is_write, uint32_t addr) {
  uint32_t index = (addr >> BLOCK_BITS) & (SETS - 1);
  uint32_t tag = addr >> (BLOCK_BITS + INDEX_BITS);
  now++;
  uint32_t block = addr >> BLOCK_BITS;
  int fa_hit = fully_associative(block);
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
  if (!seen[block]) compulsory++;              // 这个块从未出现过
  else if (fa_hit) conflict++;                 // 同样容量的全相联缓存能命中，是映射方式造成的
  else capacity++;                             // 全相联缓存也放不下
  seen[block] = 1;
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
  printf("accesses=%ld hits=%ld misses=%ld hit_rate=%.4f cycles=%ld writebacks=%ld compulsory=%ld capacity=%ld conflict=%ld\n",
         hits + misses, hits, misses, (double)hits / (hits + misses), cycles, writebacks,
         compulsory, capacity, conflict);
}
