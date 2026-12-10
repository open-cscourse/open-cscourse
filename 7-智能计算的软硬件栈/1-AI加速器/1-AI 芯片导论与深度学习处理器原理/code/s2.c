// 第 2 步：在标量处理器和主存之间加一级 32 KiB 的缓存，64 字节一行，4 路组相联，
// 最近最少使用的一路被替换，写命中只改缓存里的副本，脏行被替换时才写回主存。
#include "dlp.h"

enum { LINE = 64, SETS = 128, WAYS = 4 };
typedef struct { int valid, dirty; uint32_t tag; long used; } Line;
static Line lines[SETS][WAYS];
static long now, hits, misses;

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
  if (victim->valid && victim->dirty) st.bytes += LINE;   // 被替换的脏行先写回主存
  st.bytes += LINE;                                      // 再从主存取回整行
  victim->valid = 1;
  victim->dirty = is_write;
  victim->tag = tag;
  victim->used = now;
  return L1_LATENCY + MEM_LATENCY;
}

static void flush(void) {                            // 算完之后把留在缓存里的脏行写回
  for (int s = 0; s < SETS; s++)
    for (int w = 0; w < WAYS; w++)
      if (lines[s][w].valid && lines[s][w].dirty) st.bytes += LINE;
}

static int32_t ld(uint32_t addr, const int32_t *p) {       // 访存指令，读一个元素
  st.insts[C_MEM]++;
  st.cyc[C_MEM] += 1 + cache(addr, 0);
  return *p;
}

static void sd(uint32_t addr, int32_t *p, int32_t v) {     // 访存指令，写一个元素
  st.insts[C_MEM]++;
  st.cyc[C_MEM] += 1 + cache(addr, 1);
  *p = v;
}

static int32_t mac(int32_t acc, int32_t a, int32_t b) {    // 乘加指令
  st.insts[C_MAC]++;
  st.cyc[C_MAC] += 1;
  st.macs++;
  return acc + a * b;
}

static void ctrl(int n) {                                  // n 条地址计算与循环控制指令
  st.insts[C_CTRL] += n;
  st.cyc[C_CTRL] += n;
}

void run(int argc, char **argv) {
  (void)argc; (void)argv;
  for (int co = 0; co < CO; co++)
    for (int yo = 0; yo < HO; yo++)
      for (int xo = 0; xo < WO; xo++) {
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
  flush();
}

void report(void) {
  printf("s2");
  common();
  printf(" hit=%.4f mem=%ld ctrl=%ld per_mac=%.2f\n", (double)hits / (double)(hits + misses),
         st.cyc[C_MEM], st.cyc[C_CTRL], (double)cycles() / (double)st.macs);
}
