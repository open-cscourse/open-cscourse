// 第 5 步：片上存储只放得下每个张量的一块。三重分块循环的次序决定哪个张量留在片上，
// 也就决定了片外访存量。用法为 ./s5 <由外到内的三个维度> [一块里的输入通道数]，
// 例如 ./s5 c p i 8 让输出通道、输出位置、输入通道由外到内，每块取 8 个输入通道。
#include <string.h>
#include <stdlib.h>
#include "dlp.h"

enum { TCO = 16, TP = 14 };          // 一块里的输出通道数与输出位置块的边长
enum { NCO = CO / TCO, NX = WO / TP, NP = (HO / TP) * NX, SPAD = 64 * 1024 };

static int tci = 8, nci;             // 一块里的输入通道数，以及输入通道被切成的块数
static long w_elems, i_elems, o_elems;
static long last_w = -1, last_i = -1, last_o = -1;     // 片上现有的三块各自的块号
static int visited[NCO][NP];                           // 这一块输出是否已经算过一部分

static void move(long elems) {       // 搬运指令，在片外主存与片上存储之间搬一块数据
  st.insts[C_DMA]++;
  st.bytes += elems * ELEM;
}

static void use_w(int co_t, int ci_t) {
  long id = (long)co_t * nci + ci_t;
  if (id != last_w) move(w_elems);   // 块号变了，就把新的一块权重搬进来
  last_w = id;
}

static void use_i(int ci_t, int p_t) {
  long id = (long)ci_t * NP + p_t;
  if (id != last_i) move(i_elems);
  last_i = id;
}

static void use_o(int co_t, int p_t) {
  long id = (long)co_t * NP + p_t;
  if (id == last_o) return;
  if (last_o >= 0) move(o_elems);               // 把上一块的部分和搬回片外
  if (visited[co_t][p_t]) move(o_elems);        // 这一块算过一部分，先把部分和搬回来
  visited[co_t][p_t] = 1;
  last_o = id;
}

static void compute(int co_t, int p_t, int ci_t) {     // 算一块，块内的乘加全在片上完成
  use_w(co_t, ci_t);
  use_i(ci_t, p_t);
  use_o(co_t, p_t);
  int y0 = (p_t / NX) * TP, x0 = (p_t % NX) * TP;
  for (int yo = y0; yo < y0 + TP; yo++)
    for (int xo = x0; xo < x0 + TP; xo++)
      for (int co = co_t * TCO; co < (co_t + 1) * TCO; co++)
        for (int ky = 0; ky < KH; ky++)
          for (int kx = 0; kx < KW; kx++)
            for (int ci = ci_t * tci; ci < (ci_t + 1) * tci; ci++) {
              ofm[yo][xo][co] += ifm[yo + ky][xo + kx][ci] * wgt[co][ky][kx][ci];
              st.macs++;
            }
}

static char order[4] = "cpi";        // 三重循环由外到内的维度：c 是输出通道，p 是位置，i 是输入通道
static const char *stationary[3] = { "输入驻留", "权重驻留", "输出驻留" };

void run(int argc, char **argv) {
  int d[3] = { 0, 1, 2 };            // 0 是输出通道，1 是输出位置，2 是输入通道
  for (int i = 0; i < 3 && i + 1 < argc; i++) {
    d[i] = argv[i + 1][0] == 'c' ? 0 : argv[i + 1][0] == 'p' ? 1 : 2;
    order[i] = "cpi"[d[i]];
  }
  if (argc > 4) tci = atoi(argv[4]);
  nci = CI / tci;
  w_elems = (long)TCO * tci * KH * KW;
  i_elems = (long)tci * (TP + KH - 1) * (TP + KW - 1);
  o_elems = (long)TCO * TP * TP;

  int n[3] = { NCO, NP, nci }, k[3] = { 0, 0, 0 };
  for (k[d[0]] = 0; k[d[0]] < n[d[0]]; k[d[0]]++)
    for (k[d[1]] = 0; k[d[1]] < n[d[1]]; k[d[1]]++)
      for (k[d[2]] = 0; k[d[2]] < n[d[2]]; k[d[2]]++) compute(k[0], k[1], k[2]);
  move(o_elems);                     // 最后一块输出也要搬回片外
}

void report(void) {
  long spad = (w_elems + i_elems + o_elems) * ELEM;
  double intensity = (double)st.macs / (double)st.bytes;
  double perf = intensity * MEM_BYTES;                 // 片外带宽允许的性能
  if (perf > PEAK_MACS) perf = PEAK_MACS;              // 运算单元允许的性能
  printf("s5-%s-%d %s macs=%ld spad=%ld/%d%s moves=%ld bytes=%ld"
         " intensity=%.2f mac/cyc=%.1f util=%.3f\n",
         order, tci, stationary[order[2] == 'c' ? 0 : order[2] == 'p' ? 1 : 2], st.macs, spad,
         SPAD, spad > SPAD ? "(超出)" : "", st.insts[C_DMA], st.bytes, intensity, perf,
         perf / PEAK_MACS);
}
