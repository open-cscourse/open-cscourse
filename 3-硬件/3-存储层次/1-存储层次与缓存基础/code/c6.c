#include <stdio.h>
#include "sim.h"

enum { MEM_TIME = 100, BLOCK_BITS = 6, LEVELS = 2 };

typedef struct { int valid, dirty; uint32_t tag; uint64_t used; } Line;
typedef struct {
  int sets, ways, hit_time;
  Line *lines;
  long hits, misses;                           // 只统计处理器发出的访问，不含下级写回
} Cache;

static Line l1_lines[128 * 4], l2_lines[512 * 8];
static Cache cache[LEVELS] = {
  { .sets = 128, .ways = 4, .hit_time = 4,  .lines = l1_lines },   // L1：32 KiB，4 路，命中时间 4 周期
  { .sets = 512, .ways = 8, .hit_time = 12, .lines = l2_lines },   // L2：256 KiB，8 路，命中时间 12 周期
};
static uint64_t now;
static long accesses, cycles;

// 访问第 lvl 级缓存，返回这次访问花的周期数。demand 为 0 表示这是下级写回，不计入统计。
static int access_level(int lvl, uint32_t addr, int is_write, int demand) {
  if (lvl == LEVELS) return MEM_TIME;
  Cache *c = &cache[lvl];
  uint32_t block = addr >> BLOCK_BITS;
  uint32_t index = block % c->sets, tag = block / c->sets;
  Line *set = &c->lines[index * c->ways];
  now++;
  Line *victim = &set[0];
  for (int w = 0; w < c->ways; w++) {
    Line *l = &set[w];
    if (l->valid && l->tag == tag) {
      if (demand) c->hits++;
      l->used = now;
      if (is_write) l->dirty = 1;
      return c->hit_time;
    }
    if (l->used < victim->used) victim = l;
  }
  if (demand) c->misses++;
  if (victim->valid && victim->dirty)          // 脏块写入下一级；写缓冲吸收这部分时间
    access_level(lvl + 1, (victim->tag * c->sets + index) << BLOCK_BITS, 1, 0);
  int t = c->hit_time + access_level(lvl + 1, addr, 0, demand);   // 缺失时到下一级取块
  victim->valid = 1;
  victim->dirty = is_write;
  victim->tag = tag;
  victim->used = now;
  return t;
}

void cache_access(int is_write, uint32_t addr) {
  accesses++;
  cycles += access_level(0, addr, is_write, 1);
}

void report(void) {
  double m1 = (double)cache[0].misses / accesses;                 // L1 的局部缺失率
  double m2 = (double)cache[1].misses / cache[0].misses;          // L2 的局部缺失率
  printf("accesses=%ld l1_miss=%.4f l2_miss=%.4f amat=%.4f formula=%.4f\n", accesses, m1, m2,
         (double)cycles / accesses, cache[0].hit_time + m1 * (cache[1].hit_time + m2 * MEM_TIME));
}
