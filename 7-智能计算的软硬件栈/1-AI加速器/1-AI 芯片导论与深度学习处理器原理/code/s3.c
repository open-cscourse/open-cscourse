// 第 3 步：机器与第 2 步完全相同，只把循环分块，让一块数据搬进缓存之后被反复使用。
// 参数为 ideal 时假定访存不花时间（数据照样搬），剩下的周期就是指令本身的开销。
#include <string.h>
#include "dlp.h"

enum { TCO = 16, TP = 4 };   // 每次处理 16 个输出通道上 4×4 个输出位置

enum { LINE = 64, SETS = 128, WAYS = 4 };
typedef struct { int valid, dirty; uint32_t tag; long used; } Line;
static Line lines[SETS][WAYS];
static long now, hits, misses;
static int ideal;

static int cache(uint32_t addr, int is_write) {      // 返回这次访问花掉的周期数
  uint32_t block = addr / LINE, index = block % SETS, tag = block / SETS;
  now++;
  Line *victim = &lines[index][0];
  for (int w = 0; w < WAYS; w++) {
    Line *l = &lines[index][w];
    if (l->valid && l->tag == tag) {
      hits++;
      l->used = now;
      if (is_write) l->dirty = 1;
      return L1_LATENCY;
    }
    if (l->used < victim->used) victim = l;
  }
  misses++;
  if (victim->valid && victim->dirty) st.bytes += LINE;
  st.bytes += LINE;
  victim->valid = 1;
  victim->dirty = is_write;
  victim->tag = tag;
  victim->used = now;
  return L1_LATENCY + MEM_LATENCY;
}

static void flush(void) {
  for (int s = 0; s < SETS; s++)
    for (int w = 0; w < WAYS; w++)
      if (lines[s][w].valid && lines[s][w].dirty) st.bytes += LINE;
}

static int32_t ld(uint32_t addr, const int32_t *p) {
  int t = cache(addr, 0);
  st.insts[C_MEM]++;
  st.cyc[C_MEM] += 1 + (ideal ? 0 : t);
  return *p;
}

static void sd(uint32_t addr, int32_t *p, int32_t v) {
  int t = cache(addr, 1);
  st.insts[C_MEM]++;
  st.cyc[C_MEM] += 1 + (ideal ? 0 : t);
  *p = v;
}

static int32_t mac(int32_t acc, int32_t a, int32_t b) {
  st.insts[C_MAC]++;
  st.cyc[C_MAC] += 1;
  st.macs++;
  return acc + a * b;
}

static void ctrl(int n) {
  st.insts[C_CTRL] += n;
  st.cyc[C_CTRL] += n;
}

static void block(int co0, int y0, int x0) {     // 算一块，块内的循环与第 2 步完全相同
  for (int co = co0; co < co0 + TCO; co++)
    for (int yo = y0; yo < y0 + TP; yo++)
      for (int xo = x0; xo < x0 + TP; xo++) {
        int32_t acc = 0;
        for (int ky = 0; ky < KH; ky++)
          for (int kx = 0; kx < KW; kx++)
            for (int ci = 0; ci < CI; ci++) {
              int32_t a = ld(A_IFM(yo + ky, xo + kx, ci), &ifm[yo + ky][xo + kx][ci]);
              int32_t w = ld(A_WGT(co, ky, kx, ci), &wgt[co][ky][kx][ci]);
              acc = mac(acc, a, w);
              ctrl(4);
            }
        sd(A_OFM(yo, xo, co), &ofm[yo][xo][co], acc);
        ctrl(4);
      }
}

void run(int argc, char **argv) {
  ideal = (argc > 1 && strcmp(argv[1], "ideal") == 0);
  for (int co0 = 0; co0 < CO; co0 += TCO)        // 一块是 16 个输出通道上的 4×4 个输出位置
    for (int y0 = 0; y0 < HO; y0 += TP)
      for (int x0 = 0; x0 < WO; x0 += TP)
        block(co0, y0, x0);
  flush();
}

void report(void) {
  printf("s3%s", ideal ? "-ideal" : "");
  common();
  printf(" hit=%.4f mem=%ld ctrl=%ld per_mac=%.2f\n", (double)hits / (double)(hits + misses),
         st.cyc[C_MEM], st.cyc[C_CTRL], (double)cycles() / (double)st.macs);
}
