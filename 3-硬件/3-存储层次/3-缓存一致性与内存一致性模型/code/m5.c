// 在 m4.c 的基础上加入屏障指令，在每个核的写和读之间插入屏障，再穷举 SB 石蕊测试的所有调度。
// 用法：./m5 buffer 表示有存储缓冲，./m5 sc 表示没有存储缓冲。
#include <stdio.h>
#include <stdlib.h>
#include "m2.c"

enum { STORE, LOAD, FENCE };
typedef struct { int kind; uint32_t addr; uint32_t value; } Op;      // 读指令的 value 和屏障的 addr、value 不用
enum { X = 0x100, Y = 0x200, LEN = 3 };                             // x 和 y 在不同的缓存块里
static const Op prog[CORES][LEN] = {
  { { STORE, X, 1 }, { FENCE, 0, 0 }, { LOAD, Y, 0 } },                   // 核 0 执行 x = 1; fence; r1 = y;
  { { STORE, Y, 1 }, { FENCE, 0, 0 }, { LOAD, X, 0 } },                   // 核 1 执行 y = 1; fence; r2 = x;
};

// 每个核有一个先进先出的存储缓冲，存放已经执行但还没有写进缓存的写操作
enum { BUF = 4 };
typedef struct { uint32_t addr, value; } Entry;
static struct { Entry e[BUF]; int n; } sb[CORES];
static int use_buffer;
static int pc[CORES];                       // 每个核下一条要执行的指令
static uint32_t reg[CORES];                 // 每个核的读指令的结果，r1 和 r2

// 读指令先在本核的存储缓冲里从新到旧查找同一地址，找到就直接取用，否则读缓存。
static uint32_t load(int c, uint32_t addr) {
  for (int i = sb[c].n - 1; i >= 0; i--)
    if (sb[c].e[i].addr == addr) return sb[c].e[i].value;
  return core_load(c, addr);
}

// 把缓冲里最老的写操作真正写进缓存，这时它才对其他核可见。
static void drain(int c) {
  core_store(c, sb[c].e[0].addr, sb[c].e[0].value);
  for (int i = 1; i < sb[c].n; i++) sb[c].e[i - 1] = sb[c].e[i];
  sb[c].n--;
}

// 执行核 c 的下一条指令。有存储缓冲时，写指令只是进入缓冲，核马上就可以继续往下执行。
static void exec(int c) {
  const Op *op = &prog[c][pc[c]++];
  if (op->kind == FENCE) return;                    // 屏障本身不做什么，它只是在 enabled 里等待缓冲排空
  if (op->kind == LOAD) reg[c] = load(c, op->addr);
  else if (use_buffer) sb[c].e[sb[c].n++] = (Entry){ op->addr, op->value };
  else core_store(c, op->addr, op->value);
}

// 事件 2c 是核 c 执行下一条指令，事件 2c+1 是核 c 的存储缓冲排空一项。
// 屏障要等本核的存储缓冲排空之后才能执行，它后面的指令也就都在这些写对其他核可见之后才执行。
static int enabled(int ev) {
  int c = ev / 2;
  if (ev % 2) return sb[c].n > 0;
  if (pc[c] >= LEN) return 0;
  return prog[c][pc[c]].kind == FENCE ? sb[c].n == 0 : sb[c].n < BUF;
}

static void run(const int *path, int len) {         // 从初始状态出发，依次发生 path 中的事件
  memset(cache, 0, sizeof cache); memset(mem, 0, sizeof mem);
  memset(sb, 0, sizeof sb); memset(pc, 0, sizeof pc); memset(reg, 0, sizeof reg);
  for (int i = 0; i < len; i++) { if (path[i] % 2) drain(path[i] / 2); else exec(path[i] / 2); }
}

static int outcome[2][2];                           // 每种 (r1, r2) 出现在多少种调度里

// 深度优先枚举所有调度，每走一步都重放一遍已有的路径，再看下一步有哪些事件可以发生。
static void explore(int *path, int depth) {
  int next[2 * CORES], n = 0;
  run(path, depth);
  for (int ev = 0; ev < 2 * CORES; ev++) if (enabled(ev)) next[n++] = ev;
  if (n == 0) { outcome[reg[0]][reg[1]]++; return; }   // 所有指令都执行完，缓冲也排空了
  for (int i = 0; i < n; i++) { path[depth] = next[i]; explore(path, depth + 1); }
}

int main(int argc, char **argv) {
  use_buffer = argc > 1 && !strcmp(argv[1], "buffer");
  int path[64];
  explore(path, 0);
  for (int r1 = 0; r1 < 2; r1++)
    for (int r2 = 0; r2 < 2; r2++) printf("r1=%d r2=%d schedules=%d\n", r1, r2, outcome[r1][r2]);
  return 0;
}
