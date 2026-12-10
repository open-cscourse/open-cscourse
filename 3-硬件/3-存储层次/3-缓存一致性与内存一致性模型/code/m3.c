#include <assert.h>
#include <stdio.h>
#include <string.h>
#include "sim.h"

enum { BLOCK_BITS = 6, INDEX_BITS = 7, WAYS = 4 };
enum { SETS = 1 << INDEX_BITS, BLOCK_WORDS = 1 << (BLOCK_BITS - 2), BLOCKS = MEM_WORDS / BLOCK_WORDS };

typedef enum { I, S, M } State;             // 缓存里的状态与 MSI 相同
typedef struct { State state; uint32_t tag; uint64_t used; uint32_t data[BLOCK_WORDS]; } Line;
static Line cache[CORES][SETS][WAYS];
static uint32_t mem[MEM_WORDS];
static uint64_t now;
static long hits, misses, probes;           // probes 统计到达其他核缓存的消息数，即其他核被打扰的次数

// 目录为主存里的每个块保存一项，记录哪些核有副本，以及唯一的副本是否被修改过。
typedef struct { uint32_t sharers; int dirty; } DirEntry;   // sharers 的第 i 位为 1 表示核 i 有副本
static DirEntry dir[BLOCKS];

// 核与目录之间交换的各种消息，以及每种消息发送过的次数
typedef enum { READ_REQ, WRITE_REQ, UPGRADE_REQ, INV, INV_ACK, FETCH, FETCH_INV, WB_DATA, DATA, GRANT,
               PUT_M, PUT_S, NMSG } Msg;
static const char *msg_name[NMSG] = { "read_req", "write_req", "upgrade_req", "inv", "inv_ack", "fetch",
                                      "fetch_inv", "wb_data", "data", "grant", "put_m", "put_s" };
static long msgs[NMSG];
static void send(Msg m) { msgs[m]++; if (m == INV || m == FETCH || m == FETCH_INV) probes++; }

static uint32_t *home(uint32_t block) { return &mem[block * BLOCK_WORDS]; }

static Line *find(int c, uint32_t addr) {
  uint32_t block = addr >> BLOCK_BITS;
  Line *set = cache[c][block % SETS];
  for (int w = 0; w < WAYS; w++)
    if (set[w].state != I && set[w].tag == block / SETS) return &set[w];
  return NULL;
}

// 替换出一行时必须通知目录，目录里的共享者才始终是准确的。
static Line *fill(int c, uint32_t addr) {
  uint32_t block = addr >> BLOCK_BITS, index = block % SETS;
  Line *set = cache[c][index], *v = &set[0];
  for (int w = 0; w < WAYS; w++) {
    if (set[w].state == I) { v = &set[w]; break; }
    if (set[w].used < v->used) v = &set[w];
  }
  if (v->state != I) {
    uint32_t old = v->tag * SETS + index;
    if (v->state == M) { memcpy(home(old), v->data, sizeof v->data); send(PUT_M); dir[old].dirty = 0; }
    else send(PUT_S);
    dir[old].sharers &= ~(1u << c);
  }
  v->tag = block / SETS;
  memcpy(v->data, home(block), sizeof v->data);
  return v;
}

// 目录收到核 c 对 addr 所在块的读请求（c 没有副本）。
static void dir_read(int c, uint32_t addr) {
  DirEntry *d = &dir[addr >> BLOCK_BITS];
  send(READ_REQ);
  if (d->dirty) {                           // 唯一的副本被修改过，先向它的持有者要回最新数据
    int o = __builtin_ctz(d->sharers);
    Line *l = find(o, addr);
    send(FETCH);
    memcpy(home(addr >> BLOCK_BITS), l->data, sizeof l->data);
    send(WB_DATA);
    l->state = S;
    d->dirty = 0;
  }
  send(DATA);                               // 主存里的数据是最新的，回复给请求者
  d->sharers |= 1u << c;
}

// 目录收到核 c 对 addr 所在块的写请求。have_copy 为真表示 c 已有只读副本，只需要升级权限。
static void dir_write(int c, uint32_t addr, int have_copy) {
  DirEntry *d = &dir[addr >> BLOCK_BITS];
  send(have_copy ? UPGRADE_REQ : WRITE_REQ);
  if (d->dirty) {                           // 唯一的副本在别的核手里，取回数据并让它作废
    int o = __builtin_ctz(d->sharers);
    Line *l = find(o, addr);
    send(FETCH_INV);
    memcpy(home(addr >> BLOCK_BITS), l->data, sizeof l->data);
    send(WB_DATA);
    l->state = I;
  } else {
    for (int o = 0; o < CORES; o++)         // 向所有其他共享者发送作废消息，并等它们逐一确认
      if (o != c && (d->sharers >> o & 1)) { send(INV); find(o, addr)->state = I; send(INV_ACK); }
  }
  send(have_copy ? GRANT : DATA);
  d->sharers = 1u << c;
  d->dirty = 1;
}

// 目录项必须与各个缓存里的实际状态一致，并且满足单写多读。
static void check(uint32_t addr) {
  DirEntry *d = &dir[addr >> BLOCK_BITS];
  uint32_t actual = 0;
  int owners = 0;
  for (int c = 0; c < CORES; c++) {
    Line *l = find(c, addr);
    if (!l) continue;
    actual |= 1u << c;
    if (l->state == M) owners++;
    else assert(!memcmp(l->data, home(addr >> BLOCK_BITS), sizeof l->data));
  }
  assert(actual == d->sharers);
  assert(d->dirty == owners && (owners == 0 || __builtin_popcount(actual) == 1));
}

uint32_t core_load(int c, uint32_t addr) {
  Line *l = find(c, addr);
  if (l) hits++;
  else { misses++; dir_read(c, addr); l = fill(c, addr); l->state = S; }
  l->used = ++now;
  check(addr);
  return l->data[(addr >> 2) % BLOCK_WORDS];
}

void core_store(int c, uint32_t addr, uint32_t value) {
  Line *l = find(c, addr);
  if (l && l->state == M) hits++;
  else if (l) { hits++; dir_write(c, addr, 1); }
  else { misses++; dir_write(c, addr, 0); l = fill(c, addr); }
  l->state = M;
  l->used = ++now;
  l->data[(addr >> 2) % BLOCK_WORDS] = value;
  check(addr);
}

void report(void) {
  long total = 0;
  for (int m = 0; m < NMSG; m++) { printf("%s=%ld ", msg_name[m], msgs[m]); total += msgs[m]; }
  printf("hits=%ld misses=%ld messages=%ld probes=%ld\n", hits, misses, total, probes);
}
