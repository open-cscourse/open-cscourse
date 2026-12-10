#include <assert.h>
#include <stdio.h>
#include <string.h>
#include "sim.h"

enum { BLOCK_BITS = 6, INDEX_BITS = 7, WAYS = 4 };
enum { SETS = 1 << INDEX_BITS, BLOCK_WORDS = 1 << (BLOCK_BITS - 2) };

typedef enum { I, S, E, M } State;         // 无效、共享、独占（只有自己有，与主存一致）、已修改（独占且比主存新）
typedef struct { State state; uint32_t tag; uint64_t used; uint32_t data[BLOCK_WORDS]; } Line;
static Line cache[CORES][SETS][WAYS];
static uint32_t mem[MEM_WORDS];
static uint64_t now;
static long hits, misses, writebacks, flushes, snoops, silent;   // silent 统计 E 悄悄变成 M 的次数
static long bus_rd, bus_rdx, bus_upgr;     // 三种总线事务各发生了多少次

static uint32_t *home(uint32_t block) { return &mem[block * BLOCK_WORDS]; }

static Line *find(int c, uint32_t addr) {
  uint32_t block = addr >> BLOCK_BITS;
  Line *set = cache[c][block % SETS];
  for (int w = 0; w < WAYS; w++)
    if (set[w].state != I && set[w].tag == block / SETS) return &set[w];
  return NULL;
}

static Line *fill(int c, uint32_t addr) {
  uint32_t block = addr >> BLOCK_BITS, index = block % SETS;
  Line *set = cache[c][index], *v = &set[0];
  for (int w = 0; w < WAYS; w++) {
    if (set[w].state == I) { v = &set[w]; break; }
    if (set[w].used < v->used) v = &set[w];
  }
  if (v->state == M) {                     // 只有已修改的块需要写回，共享的块直接丢弃
    memcpy(home(v->tag * SETS + index), v->data, sizeof v->data);
    writebacks++;
  }
  v->tag = block / SETS;
  memcpy(v->data, home(block), sizeof v->data);
  return v;
}

typedef enum { BUS_RD, BUS_RDX, BUS_UPGR } Bus;

// 核 c 在总线上发出一次事务，其余每个核的缓存都监听这个地址，按 MESI 协议作出反应。
// 返回值表示其他核里是否有这个块的副本，这是总线上的“共享”信号线。
static int bus(int c, Bus type, uint32_t addr) {
  int shared = 0;
  if (type == BUS_RD) bus_rd++; else if (type == BUS_RDX) bus_rdx++; else bus_upgr++;
  for (int o = 0; o < CORES; o++) {
    if (o == c) continue;
    snoops++;                              // 每个其他核都要查一次标记
    Line *l = find(o, addr);
    if (!l) continue;
    shared = 1;
    if (l->state == M) {                   // 持有最新数据的核把块写回主存，请求者随后从主存取到新值
      memcpy(home(addr >> BLOCK_BITS), l->data, sizeof l->data);
      flushes++;
    }
    l->state = type == BUS_RD ? S : I;     // 别人要读，自己降为共享；别人要写，自己的副本作废
  }
  return shared;
}

// 检查单写多读的不变式。独占或已修改的副本最多一个，它存在时别的核都没有副本；
// 共享和独占的副本与主存中的数据一致。
static void check(uint32_t addr) {
  int owners = 0, sharers = 0;
  for (int c = 0; c < CORES; c++) {
    Line *l = find(c, addr);
    if (!l) continue;
    if (l->state == S) sharers++; else owners++;
    if (l->state != M) assert(!memcmp(l->data, home(addr >> BLOCK_BITS), sizeof l->data));
  }
  assert(owners == 0 || (owners == 1 && sharers == 0));
}

uint32_t core_load(int c, uint32_t addr) {
  Line *l = find(c, addr);
  if (l) hits++;
  else { misses++; int shared = bus(c, BUS_RD, addr); l = fill(c, addr); l->state = shared ? S : E; }
  l->used = ++now;
  check(addr);
  return l->data[(addr >> 2) % BLOCK_WORDS];
}

void core_store(int c, uint32_t addr, uint32_t value) {
  Line *l = find(c, addr);
  if (l) {
    hits++;
    if (l->state == S) bus(c, BUS_UPGR, addr);   // 自己有只读副本，只需要让别人作废，不用再取数据
    else if (l->state == E) silent++;            // 独占的副本不需要通知任何人，直接变成已修改
  } else { misses++; bus(c, BUS_RDX, addr); l = fill(c, addr); }
  l->state = M;
  l->used = ++now;
  l->data[(addr >> 2) % BLOCK_WORDS] = value;
  check(addr);
}

void report(void) {
  printf("hits=%ld misses=%ld bus_rd=%ld bus_rdx=%ld bus_upgr=%ld writebacks=%ld flushes=%ld "
         "transactions=%ld snoops=%ld silent=%ld\n", hits, misses, bus_rd, bus_rdx, bus_upgr, writebacks, flushes,
         bus_rd + bus_rdx + bus_upgr + writebacks, snoops, silent);
}
