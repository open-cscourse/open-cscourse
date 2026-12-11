// 第 3 步：片上便笺存储分成输入、权重、输出三块，各有容量和一个每周期 PORT 字节的端口，
// 块与块之间由搬运指令在片外主存与便笺之间搬数据。阵列与搬运引擎仍然轮流工作，不重叠。
// 用法为 ./d3 <由外到内的三个维度> [一块里的输入通道数]，例如 ./d3 c p i 32。
#include <string.h>
#include <stdlib.h>
#include "dlp.h"

enum { N = 16, TCO = 16, TP = 14 };            // 阵列边长；一块里的输出通道数与位置块边长
enum { NCO = CO / TCO, NX = WO / TP, NP = (HO / TP) * NX, IW = TP + KW - 1 };
enum { SPAD_I = 64 * 1024, SPAD_W = 64 * 1024, SPAD_O = 32 * 1024, PORT = 64 };

static int32_t si[SPAD_I / ELEM];              // 输入便笺，按 [y][x][ci] 存放一块输入
static int32_t sw[SPAD_W / ELEM];              // 权重便笺，按 [co][ky][kx][ci] 存放一块权重
static int32_t so[SPAD_O / ELEM];              // 输出便笺，按 [y][x][co] 存放一块输出
static int tci = 32, nci;                      // 一块里的输入通道数，以及输入通道的块数
static long w_elems, i_elems, o_elems;         // 三块各自的元素个数

#define IDX_I(y, x, ci) (((y) * IW + (x)) * tci + (ci))
#define IDX_W(co, ky, kx, ci) ((((co) * KH + (ky)) * KW + (kx)) * tci + (ci))
#define IDX_O(y, x, co) (((y) * TP + (x)) * TCO + (co))

static void dma(long elems) {                  // 搬运指令：等第一个字节到达，再按带宽传完
  st.insts[C_DMA]++;
  st.cyc[C_DMA] += MEM_LATENCY + elems * ELEM / MEM_BYTES;
  st.bytes += elems * ELEM;
}

static int32_t w[N][N], x[N][N], p[N][N];      // 阵列里的权重、输入与部分和寄存器
static int y0, x0, cis;                        // 当前分块在块内的位置

static void wload(int ky, int kx) {            // 权重从便笺逐行移入阵列，每拍一行
  st.insts[C_MEM]++;
  st.cyc[C_MEM] += N;
  for (int r = 0; r < N; r++)
    for (int c = 0; c < N; c++) w[r][c] = sw[IDX_W(c, ky, kx, cis + r)];
}

// 矩阵指令：L 个输入向量逐拍从便笺推进阵列，结果从底部流出写进输出便笺。
// first 为真时这是这一块输出的第一遍，结果直接写入而不是累加。
static void stream(long L, int ky, int kx, int first) {
  st.insts[C_MAC]++;
  for (long t = 0; t < L + 2 * N - 2; t++) {
    for (int r = 0; r < N; r++) {
      long k = t - r;
      x[r][0] = (k >= 0 && k < L) ? si[IDX_I(k / TP + ky, k % TP + kx, cis + r)] : 0;
    }
    for (int c = 0; c < N; c++) p[0][c] = 0;
    for (int c = 0; c < N; c++) {
      long k = t - (N - 1) - c;
      int32_t v = p[N - 1][c] + x[N - 1][c] * w[N - 1][c];
      if (k < 0 || k >= L) continue;
      if (first) so[IDX_O(k / TP, k % TP, c)] = v;
      else so[IDX_O(k / TP, k % TP, c)] += v;
      st.macs += N;
    }
    for (int r = N - 1; r > 0; r--)
      for (int c = 0; c < N; c++) p[r][c] = p[r - 1][c] + x[r - 1][c] * w[r - 1][c];
    for (int c = N - 1; c > 0; c--)
      for (int r = 0; r < N; r++) x[r][c] = x[r][c - 1];
    st.cyc[C_MAC]++;
  }
}

static void ctrl(int k) {
  st.insts[C_CTRL] += k;
  st.cyc[C_CTRL] += k;
}

static long last_w = -1, last_i = -1, last_o = -1;     // 便笺里现有的三块各自的块号
static int visited[NCO][NP], o_co, o_p, o_fresh;       // 某块输出是否已经算过一部分

static void use_w(int co_t, int ci_t) {                // 要用的权重块不在便笺里就搬进来
  long id = (long)co_t * nci + ci_t;
  if (id != last_w) {
    for (int co = 0; co < TCO; co++)
      for (int ky = 0; ky < KH; ky++)
        for (int kx = 0; kx < KW; kx++)
          for (int ci = 0; ci < tci; ci++)
            sw[IDX_W(co, ky, kx, ci)] = wgt[co_t * TCO + co][ky][kx][ci_t * tci + ci];
    dma(w_elems);
  }
  last_w = id;
}

static void use_i(int ci_t, int p_t) {
  long id = (long)ci_t * NP + p_t;
  if (id != last_i) {
    int by = (p_t / NX) * TP, bx = (p_t % NX) * TP;
    for (int y = 0; y < IW; y++)
      for (int xx = 0; xx < IW; xx++)
        for (int ci = 0; ci < tci; ci++)
          si[IDX_I(y, xx, ci)] = ifm[by + y][bx + xx][ci_t * tci + ci];
    dma(i_elems);
  }
  last_i = id;
}

static void store_o(void) {                            // 把便笺里的这块输出搬回片外
  int by = (o_p / NX) * TP, bx = (o_p % NX) * TP;
  for (int y = 0; y < TP; y++)
    for (int xx = 0; xx < TP; xx++)
      for (int co = 0; co < TCO; co++)
        ofm[by + y][bx + xx][o_co * TCO + co] = so[IDX_O(y, xx, co)];
  dma(o_elems);
}

static void use_o(int co_t, int p_t) {
  long id = (long)co_t * NP + p_t;
  if (id == last_o) return;
  if (last_o >= 0) store_o();                          // 先把上一块的部分和搬回片外
  o_co = co_t, o_p = p_t, o_fresh = 1;
  if (visited[co_t][p_t]) {                            // 这一块算过一部分，把部分和搬回来
    int by = (p_t / NX) * TP, bx = (p_t % NX) * TP;
    for (int y = 0; y < TP; y++)
      for (int xx = 0; xx < TP; xx++)
        for (int co = 0; co < TCO; co++)
          so[IDX_O(y, xx, co)] = ofm[by + y][bx + xx][co_t * TCO + co];
    dma(o_elems);
    o_fresh = 0;
  }
  visited[co_t][p_t] = 1;
  last_o = id;
}

static void compute(int co_t, int p_t, int ci_t) {     // 算一块，块内的乘加全在片上完成
  use_w(co_t, ci_t);
  use_i(ci_t, p_t);
  use_o(co_t, p_t);
  y0 = (p_t / NX) * TP, x0 = (p_t % NX) * TP;
  int fresh = o_fresh;           // 只有这块输出的第一遍才直接写入，后面都是累加
  o_fresh = 0;
  for (cis = 0; cis < tci; cis += N)
    for (int ky = 0; ky < KH; ky++)
      for (int kx = 0; kx < KW; kx++) {
        wload(ky, kx);
        stream((long)TP * TP, ky, kx, fresh && cis == 0 && ky == 0 && kx == 0);
        ctrl(4);
      }
}

static char order[4] = "cpi";    // 三重循环由外到内的维度：c 是输出通道，p 是位置，i 是输入通道
static const char *stationary[3] = { "输入驻留", "权重驻留", "输出驻留" };

void run(int argc, char **argv) {
  int d[3] = { 0, 1, 2 };        // 0 是输出通道，1 是输出位置，2 是输入通道
  for (int i = 0; i < 3 && i + 1 < argc; i++) {
    d[i] = argv[i + 1][0] == 'c' ? 0 : argv[i + 1][0] == 'p' ? 1 : 2;
    order[i] = "cpi"[d[i]];
  }
  if (argc > 4) tci = atoi(argv[4]);
  if (tci % N != 0 || CI % tci != 0) {
    printf("一块里的输入通道数要是阵列边长的倍数，并且能整除输入通道数\n");
    exit(2);
  }
  nci = CI / tci;
  w_elems = (long)TCO * KH * KW * tci;
  i_elems = (long)IW * IW * tci;
  o_elems = (long)TCO * TP * TP;

  int n[3] = { NCO, NP, nci }, k[3] = { 0, 0, 0 };
  for (k[d[0]] = 0; k[d[0]] < n[d[0]]; k[d[0]]++)
    for (k[d[1]] = 0; k[d[1]] < n[d[1]]; k[d[1]]++)
      for (k[d[2]] = 0; k[d[2]] < n[d[2]]; k[d[2]]++) compute(k[0], k[1], k[2]);
  store_o();                     // 最后一块输出也要搬回片外
}

void report(void) {
  printf("d3-%s-%d %s", order, tci, stationary[order[2] == 'c' ? 0 : order[2] == 'p' ? 1 : 2]);
  common();
  printf(" spad=%ld/%ld/%ld%s moves=%ld dma=%ld compute=%ld roof=%.1f util=%.3f\n",
         w_elems * ELEM, i_elems * ELEM, o_elems * ELEM,
         (w_elems * ELEM > SPAD_W / 2 || i_elems * ELEM > SPAD_I / 2 ||
          o_elems * ELEM > SPAD_O / 2) ? "(超出)" : "",
         st.insts[C_DMA], st.cyc[C_DMA], st.cyc[C_MAC] + st.cyc[C_MEM],
         roofline(N * N), (double)st.macs / (double)cycles() / (N * N));
}
