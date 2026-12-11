// 第 1 步：把权重便笺换成一个几级深的权重先进先出队列，再把块的次序从输出驻留换成
// 权重驻留——一块权重移入阵列之后，所有用得上它的输出位置都流过去，再换下一块权重。
// 用法为 ./t1 <o 输出驻留 | w 权重驻留> [队列深度]。
#include <string.h>
#include <stdlib.h>
#include "dlp.h"

enum { N = 256, TCO = 16, TP = 14 };           // 阵列边长；一块里的输出通道数与位置块边长
enum { NCO = CO / TCO, NX = WO / TP, NP = (HO / TP) * NX, IW = TP + KW - 1 };
enum { SPAD_I = 64 * 1024, SPAD_O = 32 * 1024, FIFO = 4 };
enum { NINST = NCO * NP * KH * KW };           // 矩阵指令的条数

static int32_t si[2][SPAD_I / ELEM / 2];       // 输入便笺的两个缓冲区
static int32_t so[2][SPAD_O / ELEM / 2];       // 输出便笺的两个缓冲区
static int32_t w[N][TCO];                      // 阵列里驻留的那一块权重
static int depth = FIFO;                       // 权重队列的深度，决定能提前取几块权重
static char order = 'w';

#define IDX_I(y, x, ci) (((y) * IW + (x)) * CI + (ci))
#define IDX_O(y, x, co) (((y) * TP + (x)) * TCO + (co))

// 一条矩阵指令算哪块权重的哪块输出位置，以及它的输入块与输出块落在哪个缓冲区
typedef struct { int co_t, tap, p_t, ib, ob; } Inst;
static Inst seq[NINST];
static int ninst;

static long t_dma, t_mac, prevL = -1;
static long ifill[2], iuse[2], ofill[2], ouse[2], wready[FIFO], wfree[FIFO];
static int icur = -1, ocur = -1, wcur = -1, last_i = -1, last_o = -1, last_w = -1, shifted = -1;
static int ob_co[2], ob_p[2], visited[NCO][NP];
static long busy_dma, busy_mac, shift_cyc, wstall, osum, wfetch;
static int wslot[NINST];                       // 每条指令要用的那块权重排在队列的哪一级
static long i_elems = (long)IW * IW * CI, o_elems = (long)TCO * TP * TP, w_elems = (long)CI * TCO;

static long mx(long a, long b) { return a > b ? a : b; }

enum { NREQ = 2048 };
static long rq_a[NREQ], rq_b[NREQ];
static int nrq;

static long grant(long ready, long dur) {      // 片外端口的仲裁，与上一步相同
  long t = ready;
  for (int moved = 1; moved;) {
    moved = 0;
    for (int i = 0; i < nrq; i++)
      if (t < rq_b[i] && rq_a[i] < t + dur) { t = rq_b[i]; moved = 1; }
  }
  rq_a[nrq] = t, rq_b[nrq++] = t + dur;
  return t;
}

static long dma(long elems, long free_at) {
  long dur = elems * ELEM / bw;
  long start = grant(free_at, dur);
  t_dma = mx(t_dma, start + dur);
  busy_dma += dur;
  st.insts[C_DMA]++;
  st.bytes += elems * ELEM;
  return start + MEM_LATENCY + dur;
}

// 权重队列：第 k 条指令要用的那块权重，如果与上一块不同就排进队列。队列深度为 d 时，
// 取数可以提前 d−1 条指令发出，这正是 TPU v1 把权重队列做成四级深的理由。
static void stage_w(int k) {
  int id = seq[k].co_t * KH * KW + seq[k].tap;
  if (id != last_w) {
    wcur = (wcur + 1) % depth;                 // 队列里下一级，它要等占着它的那块权重用完
    wready[wcur] = dma(w_elems, wfree[wcur]);
    last_w = id;
    wfetch++;
  }
  wslot[k] = wcur;
}

static void stage_d(int k) {                   // 这条指令要用的输入块与输出块
  Inst *s = &seq[k];
  if (s->p_t != last_i) {
    icur = (icur + 1) % 2;
    int by = (s->p_t / NX) * TP, bx = (s->p_t % NX) * TP;
    for (int y = 0; y < IW; y++)
      for (int xx = 0; xx < IW; xx++)
        for (int ci = 0; ci < CI; ci++) si[icur][IDX_I(y, xx, ci)] = ifm[by + y][bx + xx][ci];
    ifill[icur] = dma(i_elems, iuse[icur]);
    last_i = s->p_t;
  }
  s->ib = icur;
  int id = s->co_t * NP + s->p_t;
  if (id != last_o) {
    ocur = (ocur + 1) % 2;
    ob_co[ocur] = s->co_t, ob_p[ocur] = s->p_t;
    int by = (s->p_t / NX) * TP, bx = (s->p_t % NX) * TP;
    if (visited[s->co_t][s->p_t]) {            // 这一块算过一部分，部分和要先从片外搬回来
      for (int y = 0; y < TP; y++)
        for (int xx = 0; xx < TP; xx++)
          for (int co = 0; co < TCO; co++)
            so[ocur][IDX_O(y, xx, co)] = ofm[by + y][bx + xx][s->co_t * TCO + co];
      ofill[ocur] = dma(o_elems, ouse[ocur]);
    } else {
      memset(so[ocur], 0, sizeof so[ocur]);
      ofill[ocur] = ouse[ocur];
    }
    visited[s->co_t][s->p_t] = 1;
    last_o = id;
  }
  s->ob = ocur;
}

static void drain(int ob) {                    // 一块输出离开便笺，部分和搬回片外
  int by = (ob_p[ob] / NX) * TP, bx = (ob_p[ob] % NX) * TP;
  for (int y = 0; y < TP; y++)
    for (int xx = 0; xx < TP; xx++)
      for (int co = 0; co < TCO; co++)
        ofm[by + y][bx + xx][ob_co[ob] * TCO + co] = so[ob][IDX_O(y, xx, co)];
  ouse[ob] = dma(o_elems, t_mac);
  osum += o_elems * ELEM;
}

static void compute(int j) {
  Inst *s = &seq[j];
  int ib = s->ib, ob = s->ob, ky = s->tap / KW, kx = s->tap % KW;
  long exposed = 0;
  int id = s->co_t * KH * KW + s->tap;
  if (id != shifted) {                         // 换一块权重才移入阵列，占 N 拍
    for (int r = 0; r < CI; r++)
      for (int c = 0; c < TCO; c++) w[r][c] = wgt[s->co_t * TCO + c][ky][kx][r];
    exposed = (prevL < 0 || prevL >= N) ? 0 : N - prevL;
    shift_cyc += exposed;
    shifted = id;
  }
  long data = mx(ifill[ib], ofill[ob]);
  long base = mx(t_mac, data);
  long start = mx(base, wready[wslot[j]]);
  wstall += start - base;
  for (long k = 0; k < (long)TP * TP; k++)     // 196 个输出位置逐拍流过阵列
    for (int c = 0; c < TCO; c++) {
      int32_t v = 0;
      for (int r = 0; r < CI; r++)
        v += si[ib][IDX_I(k / TP + ky, k % TP + kx, r)] * w[r][c];
      so[ob][IDX_O(k / TP, k % TP, c)] += v;
      st.macs += CI;
    }
  st.insts[C_MAC]++;
  st.insts[C_CTRL] += 4;
  prevL = (long)TP * TP;
  long used = prevL + 2 * N - 2 + 4 + exposed;
  t_mac = start + used;
  busy_mac += used;
  iuse[ib] = t_mac;
  wfree[wslot[j]] = t_mac;
  if (j + 1 == ninst || seq[j + 1].co_t != s->co_t || seq[j + 1].p_t != s->p_t) drain(ob);
}

void run(int argc, char **argv) {
  if (argc > 1) order = argv[1][0];
  if (argc > 2) depth = atoi(argv[2]);
  if ((order != 'o' && order != 'w') || depth < 1 || depth > FIFO) {
    printf("次序只能是 o 或 w，队列深度在 1 到 4 之间\n");
    exit(2);
  }
  if (order == 'w')                            // 权重驻留：一块权重供所有输出位置块使用
    for (int co_t = 0; co_t < NCO; co_t++)
      for (int tap = 0; tap < KH * KW; tap++)
        for (int p_t = 0; p_t < NP; p_t++) seq[ninst++] = (Inst){ co_t, tap, p_t, 0, 0 };
  else                                         // 输出驻留：一块输出算完再换下一块
    for (int co_t = 0; co_t < NCO; co_t++)
      for (int p_t = 0; p_t < NP; p_t++)
        for (int tap = 0; tap < KH * KW; tap++) seq[ninst++] = (Inst){ co_t, tap, p_t, 0, 0 };

  int sd = 0, sw = 0;
  for (int j = 0; j < ninst; j++) {
    while (sd < ninst && sd <= j + 1) stage_d(sd++);
    while (sw < ninst && sw <= j + depth - 1) stage_w(sw++);
    compute(j);
  }
  st.span = mx(t_dma, t_mac);
}

void report(void) {
  long peak = (long)N * N;
  printf("t1-%c-%d", order, depth);
  common();
  printf(" shifts=%ld shift=%ld wstall=%ld psum=%ld dma=%ld mac=%ld roof=%.1f util=%.4f\n",
         wfetch, shift_cyc, wstall, osum, busy_dma, busy_mac,
         roofline(peak), (double)st.macs / (double)cycles() / (double)peak);
}
