// 第 4 步：权重、输入、输出三块便笺各给两个缓冲区，第 j+1 块的搬运与第 j 块的计算同时进行。
// 这一步起不再把各类周期相加：搬运引擎与阵列各有一条时间线，总时间取最后停下的那一拍。
// 用法为 ./d4 <由外到内的三个维度> [一块里的输入通道数] [每块便笺的缓冲区个数]。
#include <string.h>
#include <stdlib.h>
#include "dlp.h"

enum { N = 16, TCO = 16, TP = 14 };            // 阵列边长；一块里的输出通道数与位置块边长
enum { NCO = CO / TCO, NX = WO / TP, NP = (HO / TP) * NX, IW = TP + KW - 1 };
enum { SPAD_I = 64 * 1024, SPAD_W = 64 * 1024, SPAD_O = 32 * 1024, PORT = 64 };
enum { NSEQ = NCO * NP * (CI / N) };           // 分块的个数最多这么多

static int32_t si[2][SPAD_I / ELEM / 2];       // 输入便笺的两个缓冲区
static int32_t sw[2][SPAD_W / ELEM / 2];       // 权重便笺的两个缓冲区
static int32_t so[2][SPAD_O / ELEM / 2];       // 输出便笺的两个缓冲区
static int tci = 32, nci, nbuf = 2;
static long w_elems, i_elems, o_elems;

#define IDX_I(y, x, ci) (((y) * IW + (x)) * tci + (ci))
#define IDX_W(co, ky, kx, ci) ((((co) * KH + (ky)) * KW + (kx)) * tci + (ci))
#define IDX_O(y, x, co) (((y) * TP + (x)) * TCO + (co))

typedef struct { int co_t, p_t, ci_t, wb, ib, ob, fresh; } Block;   // 一个分块要算什么、用哪个缓冲区
static Block seq[NSEQ];
static int nseq;

static long t_dma, t_mac;                      // 搬运引擎与阵列各自空闲下来的那一拍
static long wfill[2], ifill[2], ofill[2];      // 三块便笺的各个缓冲区装满的那一拍
static long wuse[2], iuse[2], ouse[2];         // 各个缓冲区的旧内容不再被用到、可以覆盖的那一拍
static int wcur = -1, icur = -1, ocur = -1;    // 最近装入的是哪个缓冲区
static long last_w = -1, last_i = -1, last_o = -1;
static int visited[NCO][NP], ob_co[2], ob_p[2];
static long busy_dma, busy_mac;                // 两个部件各自忙着的周期数

static long mx(long a, long b) { return a > b ? a : b; }

enum { NREQ = 128 };
static long rq_a[NREQ], rq_b[NREQ];            // 片外端口已经被占用的那些时间段
static int nrq;

// 从 ready 之后最早的一段空闲里给这次搬运留出 dur 拍，相当于一个理想的端口仲裁器。
static long grant(long ready, long dur) {
  long t = ready;
  for (int moved = 1; moved;) {
    moved = 0;
    for (int i = 0; i < nrq; i++)
      if (t < rq_b[i] && rq_a[i] < t + dur) { t = rq_b[i]; moved = 1; }   // 撞上了就往后挪
  }
  rq_a[nrq] = t, rq_b[nrq++] = t + dur;
  return t;
}

// 搬运指令：等缓冲区空出来、等端口空出来，然后按带宽传完，返回数据到位的那一拍。
static long dma(long elems, long free_at) {
  long dur = elems * ELEM / MEM_BYTES;
  long start = grant(free_at, dur);
  t_dma = mx(t_dma, start + dur);
  busy_dma += dur;
  st.insts[C_DMA]++;
  st.bytes += elems * ELEM;
  return start + MEM_LATENCY + dur;
}

static int32_t w[N][N], x[N][N], p[N][N];
static int y0, x0, cis, buf_i, buf_w, buf_o;

static void wload(int ky, int kx) {            // 下一块权重在计算当前块时移入第二组权重寄存器
  for (int r = 0; r < N; r++)
    for (int c = 0; c < N; c++) w[r][c] = sw[buf_w][IDX_W(c, ky, kx, cis + r)];
}

static long stream(long L, int ky, int kx, int first) {    // 返回这条矩阵指令占用阵列的拍数
  for (long t = 0; t < L + 2 * N - 2; t++) {
    for (int r = 0; r < N; r++) {
      long k = t - r;
      x[r][0] = (k >= 0 && k < L) ? si[buf_i][IDX_I(k / TP + ky, k % TP + kx, cis + r)] : 0;
    }
    for (int c = 0; c < N; c++) p[0][c] = 0;
    for (int c = 0; c < N; c++) {
      long k = t - (N - 1) - c;
      int32_t v = p[N - 1][c] + x[N - 1][c] * w[N - 1][c];
      if (k < 0 || k >= L) continue;
      if (first) so[buf_o][IDX_O(k / TP, k % TP, c)] = v;
      else so[buf_o][IDX_O(k / TP, k % TP, c)] += v;
      st.macs += N;
    }
    for (int r = N - 1; r > 0; r--)
      for (int c = 0; c < N; c++) p[r][c] = p[r - 1][c] + x[r - 1][c] * w[r - 1][c];
    for (int c = N - 1; c > 0; c--)
      for (int r = 0; r < N; r++) x[r][c] = x[r][c - 1];
  }
  st.insts[C_MAC]++;
  st.insts[C_CTRL] += 4;
  return L + 2 * N - 2 + 4 + (nbuf == 1 ? N : 0);   // 单缓冲时还要停下来等权重移入
}

static void stage(int j) {                     // 把第 j 块要用的数据搬进便笺，块号没变就不搬
  Block *b = &seq[j];
  long id = (long)b->co_t * nci + b->ci_t;
  if (id != last_w) {
    wcur = (wcur + 1) % nbuf;
    for (int co = 0; co < TCO; co++)
      for (int ky = 0; ky < KH; ky++)
        for (int kx = 0; kx < KW; kx++)
          for (int ci = 0; ci < tci; ci++)
            sw[wcur][IDX_W(co, ky, kx, ci)] = wgt[b->co_t * TCO + co][ky][kx][b->ci_t * tci + ci];
    wfill[wcur] = dma(w_elems, wuse[wcur]);
    last_w = id;
  }
  b->wb = wcur;
  id = (long)b->ci_t * NP + b->p_t;
  if (id != last_i) {
    icur = (icur + 1) % nbuf;
    int by = (b->p_t / NX) * TP, bx = (b->p_t % NX) * TP;
    for (int y = 0; y < IW; y++)
      for (int xx = 0; xx < IW; xx++)
        for (int ci = 0; ci < tci; ci++)
          si[icur][IDX_I(y, xx, ci)] = ifm[by + y][bx + xx][b->ci_t * tci + ci];
    ifill[icur] = dma(i_elems, iuse[icur]);
    last_i = id;
  }
  b->ib = icur;
  id = (long)b->co_t * NP + b->p_t;
  b->fresh = 0;
  if (id != last_o) {
    ocur = (ocur + 1) % nbuf;
    ob_co[ocur] = b->co_t, ob_p[ocur] = b->p_t;
    if (visited[b->co_t][b->p_t]) {            // 这一块算过一部分，先把部分和搬回来
      int by = (b->p_t / NX) * TP, bx = (b->p_t % NX) * TP;
      for (int y = 0; y < TP; y++)
        for (int xx = 0; xx < TP; xx++)
          for (int co = 0; co < TCO; co++)
            so[ocur][IDX_O(y, xx, co)] = ofm[by + y][bx + xx][b->co_t * TCO + co];
      ofill[ocur] = dma(o_elems, ouse[ocur]);
    } else {
      b->fresh = 1;                            // 第一遍直接写入，不必先搬零进来
      ofill[ocur] = ouse[ocur];                // 但要等这个缓冲区上一次的写回搬完
    }
    visited[b->co_t][b->p_t] = 1;
    last_o = id;
  }
  b->ob = ocur;
}

static void drain(int ob) {                    // 算完的一块输出搬回片外
  int by = (ob_p[ob] / NX) * TP, bx = (ob_p[ob] % NX) * TP;
  for (int y = 0; y < TP; y++)
    for (int xx = 0; xx < TP; xx++)
      for (int co = 0; co < TCO; co++)
        ofm[by + y][bx + xx][ob_co[ob] * TCO + co] = so[ob][IDX_O(y, xx, co)];
  ouse[ob] = dma(o_elems, t_mac);              // 阵列算完这一块之后才能开始搬
}

static void compute(int j) {                   // 算一块，三块数据到位、阵列空闲才开始
  Block *b = &seq[j];
  buf_i = b->ib, buf_w = b->wb, buf_o = b->ob;
  long ready = mx(mx(wfill[b->wb], ifill[b->ib]), ofill[b->ob]);
  long start = mx(t_mac, ready), used = 0;
  y0 = (b->p_t / NX) * TP, x0 = (b->p_t % NX) * TP;
  for (cis = 0; cis < tci; cis += N)
    for (int ky = 0; ky < KH; ky++)
      for (int kx = 0; kx < KW; kx++) {
        wload(ky, kx);
        used += stream((long)TP * TP, ky, kx, b->fresh && used == 0);
      }
  t_mac = start + used;
  busy_mac += used;
  wuse[b->wb] = iuse[b->ib] = t_mac;
  if (j + 1 == nseq || seq[j + 1].co_t != b->co_t || seq[j + 1].p_t != b->p_t) drain(b->ob);
}

static char order[4] = "cpi";
static const char *stationary[3] = { "输入驻留", "权重驻留", "输出驻留" };

void run(int argc, char **argv) {
  int d[3] = { 0, 1, 2 };
  for (int i = 0; i < 3 && i + 1 < argc; i++) {
    d[i] = argv[i + 1][0] == 'c' ? 0 : argv[i + 1][0] == 'p' ? 1 : 2;
    order[i] = "cpi"[d[i]];
  }
  if (argc > 4) tci = atoi(argv[4]);
  if (argc > 5) nbuf = atoi(argv[5]);
  if (tci % N != 0 || CI % tci != 0 || nbuf < 1 || nbuf > 2) {
    printf("输入通道数要是阵列边长的倍数，缓冲区个数只能是 1 或 2\n");
    exit(2);
  }
  nci = CI / tci;
  w_elems = (long)TCO * KH * KW * tci;
  i_elems = (long)IW * IW * tci;
  o_elems = (long)TCO * TP * TP;

  int n[3] = { NCO, NP, nci }, k[3] = { 0, 0, 0 };
  for (k[d[0]] = 0; k[d[0]] < n[d[0]]; k[d[0]]++)        // 按给定的次序列出全部分块
    for (k[d[1]] = 0; k[d[1]] < n[d[1]]; k[d[1]]++)
      for (k[d[2]] = 0; k[d[2]] < n[d[2]]; k[d[2]]++)
        seq[nseq++] = (Block){ k[0], k[1], k[2], 0, 0, 0, 0 };

  int staged = 0;
  for (int j = 0; j < nseq; j++) {
    while (staged < nseq && staged <= j + nbuf - 1) stage(staged++);   // 预取后面的块
    compute(j);
  }
  st.span = mx(t_dma, t_mac);
}

void report(void) {
  printf("d4-%s-%d-%d %s", order, tci, nbuf,
         stationary[order[2] == 'c' ? 0 : order[2] == 'p' ? 1 : 2]);
  common();
  printf(" moves=%ld dma=%ld mac=%ld roof=%.1f util=%.3f\n", st.insts[C_DMA], busy_dma, busy_mac,
         roofline(N * N), (double)st.macs / (double)cycles() / (N * N));
}
