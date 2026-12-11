// 第 0 步：把上一小节那台机器的脉动阵列边长从 16 改成 256，其余一概不动——三块便笺、
// 双缓冲、输出驻留的映射、每周期 16 字节的片外端口都照旧。逐拍的填充与排空已经在上一
// 小节模拟过，这里直接用它的结论：一条流过 L 个输入向量的矩阵指令占住阵列 L+2n−2 拍。
// 用法为 ./t0 [阵列边长]。
#include <stdlib.h>
#include "dlp.h"

enum { NMAX = 256, TCO = 16, TP = 14 };        // 阵列边长的上限；一块里的输出通道数与位置块边长
enum { NCO = CO / TCO, NX = WO / TP, NP = (HO / TP) * NX, IW = TP + KW - 1 };
enum { SPAD_I = 64 * 1024, SPAD_W = 64 * 1024, SPAD_O = 32 * 1024 };
enum { NSEQ = NCO * NP };                      // 分块的个数

static int n = NMAX;                           // 阵列边长，这一步唯一改动的硬件参数
static int tci = 32;                           // 一块里的输入通道数，整个输入通道维度不切
static long w_elems, i_elems, o_elems;

static int32_t si[2][SPAD_I / ELEM / 2];       // 输入便笺的两个缓冲区
static int32_t sw[2][SPAD_W / ELEM / 2];       // 权重便笺的两个缓冲区
static int32_t so[2][SPAD_O / ELEM / 2];       // 输出便笺的两个缓冲区

#define IDX_I(y, x, ci) (((y) * IW + (x)) * tci + (ci))
#define IDX_W(co, ky, kx, ci) ((((co) * KH + (ky)) * KW + (kx)) * tci + (ci))
#define IDX_O(y, x, co) (((y) * TP + (x)) * TCO + (co))

typedef struct { int co_t, p_t, wb, ib, ob, fresh; } Block;
static Block seq[NSEQ];
static int nseq;

static long t_dma, t_mac;                      // 搬运引擎与阵列各自空闲下来的那一拍
static long wfill[2], ifill[2], ofill[2];      // 三块便笺的各个缓冲区装满的那一拍
static long wuse[2], iuse[2], ouse[2];         // 各个缓冲区的旧内容可以覆盖的那一拍
static int wcur = -1, icur = -1, ocur = -1;
static long last_w = -1, last_i = -1, last_o = -1;
static int ob_co[2], ob_p[2];
static long busy_dma, busy_mac, fill_cyc, shift_cyc, prevL = -1;

static long mx(long a, long b) { return a > b ? a : b; }

enum { NREQ = 128 };
static long rq_a[NREQ], rq_b[NREQ];
static int nrq;

// 从 ready 之后最早的一段空闲里给这次搬运留出 dur 拍，相当于一个理想的端口仲裁器。
static long grant(long ready, long dur) {
  long t = ready;
  for (int moved = 1; moved;) {
    moved = 0;
    for (int i = 0; i < nrq; i++)
      if (t < rq_b[i] && rq_a[i] < t + dur) { t = rq_b[i]; moved = 1; }
  }
  rq_a[nrq] = t, rq_b[nrq++] = t + dur;
  return t;
}

static long dma(long elems, long free_at) {    // 搬运指令，返回数据到位的那一拍
  long dur = elems * ELEM / bw;
  long start = grant(free_at, dur);
  t_dma = mx(t_dma, start + dur);
  busy_dma += dur;
  st.insts[C_DMA]++;
  st.bytes += elems * ELEM;
  return start + MEM_LATENCY + dur;
}

static int y0, x0, cis, buf_i, buf_w, buf_o;
static int32_t w[NMAX][NMAX];

// 一块权重移入阵列要 n 拍。阵列有两组权重寄存器，下一块在当前指令计算时移入，所以
// 只有流式长度短于 n 的时候才露出 n−L 拍；第一块藏在装入第一批数据的那段时间里。
static long wload(int ky, int kx, int rows, int cols) {
  for (int r = 0; r < rows; r++)
    for (int c = 0; c < cols; c++) w[r][c] = sw[buf_w][IDX_W(c, ky, kx, cis + r)];
  long exposed = (prevL < 0 || prevL >= n) ? 0 : n - prevL;
  shift_cyc += exposed;
  return exposed;
}

// 矩阵指令：L 个输入向量逐拍推进阵列，用掉 rows 行与 cols 列，占住阵列 L+2n−2 拍。
static long stream(long L, int ky, int kx, int rows, int cols, int first) {
  for (long k = 0; k < L; k++)
    for (int c = 0; c < cols; c++) {
      int32_t v = 0;
      for (int r = 0; r < rows; r++)
        v += si[buf_i][IDX_I(k / TP + ky, k % TP + kx, cis + r)] * w[r][c];
      if (first) so[buf_o][IDX_O(k / TP, k % TP, c)] = v;
      else so[buf_o][IDX_O(k / TP, k % TP, c)] += v;
      st.macs += rows;
    }
  st.insts[C_MAC]++;
  st.insts[C_CTRL] += 4;
  fill_cyc += 2 * n - 2;
  prevL = L;
  return L + 2 * n - 2 + 4;
}

static void stage(int j) {                     // 把第 j 块要用的数据搬进便笺
  Block *b = &seq[j];
  if (b->co_t != last_w) {
    wcur = (wcur + 1) % 2;
    for (int co = 0; co < TCO; co++)
      for (int ky = 0; ky < KH; ky++)
        for (int kx = 0; kx < KW; kx++)
          for (int ci = 0; ci < tci; ci++)
            sw[wcur][IDX_W(co, ky, kx, ci)] = wgt[b->co_t * TCO + co][ky][kx][ci];
    wfill[wcur] = dma(w_elems, wuse[wcur]);
    last_w = b->co_t;
  }
  b->wb = wcur;
  if (b->p_t != last_i) {
    icur = (icur + 1) % 2;
    int by = (b->p_t / NX) * TP, bx = (b->p_t % NX) * TP;
    for (int y = 0; y < IW; y++)
      for (int xx = 0; xx < IW; xx++)
        for (int ci = 0; ci < tci; ci++)
          si[icur][IDX_I(y, xx, ci)] = ifm[by + y][bx + xx][ci];
    ifill[icur] = dma(i_elems, iuse[icur]);
    last_i = b->p_t;
  }
  b->ib = icur;
  long id = (long)b->co_t * NP + b->p_t;
  if (id != last_o) {
    ocur = (ocur + 1) % 2;
    ob_co[ocur] = b->co_t, ob_p[ocur] = b->p_t;
    b->fresh = 1;                              // 整个输入通道维度在一块里，每块只算一遍
    ofill[ocur] = ouse[ocur];                  // 但要等这个缓冲区上一次的写回搬完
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
  ouse[ob] = dma(o_elems, t_mac);
}

static void compute(int j) {                   // 算一块，三块数据到位、阵列空闲才开始
  Block *b = &seq[j];
  buf_i = b->ib, buf_w = b->wb, buf_o = b->ob;
  long ready = mx(mx(wfill[b->wb], ifill[b->ib]), ofill[b->ob]);
  long start = mx(t_mac, ready), used = 0;
  int fresh = b->fresh;                        // 这一块输出的第一条指令直接写入，其余都是累加
  y0 = (b->p_t / NX) * TP, x0 = (b->p_t % NX) * TP;
  for (cis = 0; cis < tci; cis += n < tci ? n : tci) {
    int rows = n < tci - cis ? n : tci - cis;  // 阵列用得上的行数，由一块里的输入通道数决定
    for (int ky = 0; ky < KH; ky++)
      for (int kx = 0; kx < KW; kx++) {
        used += wload(ky, kx, rows, TCO);
        used += stream((long)TP * TP, ky, kx, rows, TCO, fresh);
        fresh = 0;
      }
  }
  t_mac = start + used;
  busy_mac += used;
  wuse[b->wb] = iuse[b->ib] = t_mac;
  drain(b->ob);
}

void run(int argc, char **argv) {
  if (argc > 1) n = atoi(argv[1]);
  if (n < 4 || n > NMAX || (n & (n - 1)) != 0) {
    printf("阵列边长要是 4 到 256 之间的 2 的幂\n");
    exit(2);
  }
  w_elems = (long)TCO * KH * KW * tci;
  i_elems = (long)IW * IW * tci;
  o_elems = (long)TCO * TP * TP;
  for (int co_t = 0; co_t < NCO; co_t++)       // 输出驻留：输出通道在外，输出位置在内
    for (int p_t = 0; p_t < NP; p_t++) seq[nseq++] = (Block){ co_t, p_t, 0, 0, 0, 0 };

  int staged = 0;
  for (int j = 0; j < nseq; j++) {
    while (staged < nseq && staged <= j + 1) stage(staged++);   // 预取后面的块
    compute(j);
  }
  st.span = mx(t_dma, t_mac);
}

void report(void) {
  long rows = n < tci ? n : tci, peak = (long)n * n;
  double flow = (double)(TP * TP) / (double)(TP * TP + 2 * n - 2);
  printf("t0-%d", n);
  common();
  printf(" peak=%ld shape=%.4f flow=%.3f dma=%ld mac=%ld fill=%ld shift=%ld roof=%.1f util=%.4f\n",
         peak, (double)(rows * TCO) / (double)peak, flow, busy_dma, busy_mac, fill_cyc, shift_cyc,
         roofline(peak), (double)st.macs / (double)cycles() / (double)peak);
}
