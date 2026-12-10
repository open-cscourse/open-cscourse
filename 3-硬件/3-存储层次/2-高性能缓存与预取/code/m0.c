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
static uint64_t now;                           // 递增的计数，只用来比较最近使用的先后
static long accesses;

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

static int gap;                                // 处理器发出相邻两次访存之间至少相隔的周期数
static uint64_t next_issue;                    // 处理器下一次最早可以发出访存的时刻
static uint64_t last_done;                     // 上一次访存完成的时刻

void sim_init(void) { gap = param("GAP", 1); }

void cache_access(const Access *a) {
  accesses++;
  uint64_t issue = next_issue;
  if (a->dep && issue < last_done) issue = last_done;     // 地址要等上一次访存读出的数据
  uint64_t done = issue + access_level(0, a->addr, a->is_write, 1);
  last_done = done;
  next_issue = issue + gap;
  if (next_issue < done) next_issue = done;               // 阻塞缓存：处理器要等这次访存完成
}

void report(void) {
  double m1 = (double)cache[0].misses / accesses;                 // L1 的局部缺失率
  double m2 = (double)cache[1].misses / cache[0].misses;          // L2 的局部缺失率
  printf("accesses=%ld cycles=%llu l1_miss=%.4f l2_miss=%.4f amat=%.4f formula=%.4f\n", accesses,
         (unsigned long long)next_issue, m1, m2, (double)next_issue / accesses,
         cache[0].hit_time + m1 * (cache[1].hit_time + m2 * MEM_TIME));
}
