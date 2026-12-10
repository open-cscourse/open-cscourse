#include <stdio.h>
#include <string.h>
#include "sim.h"

enum { BLOCK_BITS = 6, INDEX_BITS = 7, WAYS = 4 };
enum { SETS = 1 << INDEX_BITS, BLOCK_WORDS = 1 << (BLOCK_BITS - 2) };

typedef struct { int valid, dirty; uint32_t tag; uint64_t used; uint32_t data[BLOCK_WORDS]; } Line;
static Line cache[CORES][SETS][WAYS];      // 每个核一个私有缓存，结构与 3.3.1 的写回缓存相同，但每行多存了数据
static uint32_t mem[MEM_WORDS];            // 所有核共享的主存
static uint64_t now;
static long hits, misses, writebacks;

static uint32_t *home(uint32_t block) { return &mem[block * BLOCK_WORDS]; }   // 块在主存里的位置

static Line *find(int c, uint32_t addr) {
  uint32_t block = addr >> BLOCK_BITS;
  Line *set = cache[c][block % SETS];
  for (int w = 0; w < WAYS; w++)
    if (set[w].valid && set[w].tag == block / SETS) return &set[w];
  return NULL;
}

// 在核 c 的缓存里为 addr 所在的块腾出一行，脏的受害者先写回主存，再从主存装入这个块。
static Line *fill(int c, uint32_t addr) {
  uint32_t block = addr >> BLOCK_BITS, index = block % SETS;
  Line *set = cache[c][index], *v = &set[0];
  for (int w = 0; w < WAYS; w++) {
    if (!set[w].valid) { v = &set[w]; break; }
    if (set[w].used < v->used) v = &set[w];
  }
  if (v->valid && v->dirty) {
    memcpy(home(v->tag * SETS + index), v->data, sizeof v->data);
    writebacks++;
  }
  v->valid = 1; v->dirty = 0; v->tag = block / SETS;
  memcpy(v->data, home(block), sizeof v->data);
  return v;
}

uint32_t core_load(int c, uint32_t addr) {
  Line *l = find(c, addr);
  if (l) hits++; else { misses++; l = fill(c, addr); }
  l->used = ++now;
  return l->data[(addr >> 2) % BLOCK_WORDS];
}

void core_store(int c, uint32_t addr, uint32_t value) {
  Line *l = find(c, addr);
  if (l) hits++; else { misses++; l = fill(c, addr); }
  l->used = ++now;
  l->data[(addr >> 2) % BLOCK_WORDS] = value;
  l->dirty = 1;                            // 写回缓存只改自己的副本，不通知任何人
}

void report(void) {
  printf("hits=%ld misses=%ld writebacks=%ld\n", hits, misses, writebacks);
}
