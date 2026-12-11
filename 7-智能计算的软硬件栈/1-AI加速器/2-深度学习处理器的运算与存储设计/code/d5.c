// 第 5 步：K 个核各带自己的三块便笺与双缓冲，共享同一个片外端口。任务按输出通道或
// 输出位置划分给各核。用法为 ./d5 <核数 1、2 或 4> <划分方式 c 或 p> [片外带宽的倍数]。
// 搬运请求按各核发出的先后占用端口，所以总时间同时受各核的计算时间与端口占用限制。
#include <string.h>
#include <stdlib.h>
#include "dlp.h"

enum { N = 16, TP = 14, KMAX = 4 };            // 阵列边长；输出位置块的边长；最多的核数
enum { NX = WO / TP, NP = (HO / TP) * NX, IW = TP + KW - 1, TCI = CI };
enum { SPAD_I = 64 * 1024, SPAD_W = 64 * 1024, SPAD_O = 32 * 1024 };
enum { NSEQ = CO / N * NP };                   // 一个核最多算这么多块

static int32_t si[KMAX][2][SPAD_I / ELEM / 2]; // 每个核的输入便笺，两个缓冲区
static int32_t sw[KMAX][2][SPAD_W / ELEM / 2];
static int32_t so[KMAX][2][SPAD_O / ELEM / 2];
static int K = 4, TCO = N, NCO, bw = 1;        // 核数；一块里的输出通道数；片外带宽的倍数
static char how = 'p';                         // 划分方式：c 按输出通道，p 按输出位置
static long w_elems, i_elems, o_elems;

#define IDX_I(y, x, ci) (((y) * IW + (x)) * TCI + (ci))
#define IDX_W(co, ky, kx, ci) ((((co) * KH + (ky)) * KW + (kx)) * TCI + (ci))
#define IDX_O(y, x, co) (((y) * TP + (x)) * TCO + (co))

typedef struct { int co_t, p_t, wb, ib, ob, fresh; } Block;
typedef struct {                               // 一个核的全部状态
  Block seq[NSEQ];
  int nseq, wcur, icur, ocur, ib, ob, ob_co[2], ob_p[2];
  long t_mac, busy, last_w, last_i;
  long wfill[2], ifill[2], ofill[2], wuse[2], iuse[2], ouse[2];
  int32_t w[N][N], x[N][N], p[N][N];
} Core;
static Core core[KMAX];
static long t_dma, busy_dma;                   // 共享的片外端口空闲下来的那一拍与它的忙碌周期

static long mx(long a, long b) { return a > b ? a : b; }

enum { NREQ = 128 };
static long rq_a[NREQ], rq_b[NREQ];            // 片外端口已经被占用的那些时间段
static int nrq;

// 从 ready 之后最早的一段空闲里给这次搬运留出 dur 拍。K 个核的请求都到这里排队，
// 谁先找到空闲时段谁先搬，相当于一个理想的端口仲裁器。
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

static long dma(long elems, long free_at) {    // 搬运指令，K 个核的请求共用这一个端口
  long dur = elems * ELEM / (MEM_BYTES * bw);
  long start = grant(free_at, dur);
  t_dma = mx(t_dma, start + dur);
  busy_dma += dur;
  st.insts[C_DMA]++;
  st.bytes += elems * ELEM;
  return start + MEM_LATENCY + dur;
}

// 矩阵指令：阵列有 N 行，但只有 TCO 列在算，结果在第 k+N+TCO−3 拍从底部流出。
static long stream(Core *q, int b, long L, int cis, int ky, int kx, int first) {
  int32_t(*w)[N] = q->w, (*x)[N] = q->x, (*p)[N] = q->p;
  for (long t = 0; t < L + N + TCO - 2; t++) {
    for (int r = 0; r < N; r++) {
      long k = t - r;
      x[r][0] = (k >= 0 && k < L) ? si[b][q->ib][IDX_I(k / TP + ky, k % TP + kx, cis + r)] : 0;
    }
    for (int c = 0; c < TCO; c++) p[0][c] = 0;
    for (int c = 0; c < TCO; c++) {
      long k = t - (N - 1) - c;
      int32_t v = p[N - 1][c] + x[N - 1][c] * w[N - 1][c];
      if (k < 0 || k >= L) continue;
      if (first) so[b][q->ob][IDX_O(k / TP, k % TP, c)] = v;
      else so[b][q->ob][IDX_O(k / TP, k % TP, c)] += v;
      st.macs += N;
    }
    for (int r = N - 1; r > 0; r--)
      for (int c = 0; c < TCO; c++) p[r][c] = p[r - 1][c] + x[r - 1][c] * w[r - 1][c];
    for (int c = TCO - 1; c > 0; c--)
      for (int r = 0; r < N; r++) x[r][c] = x[r][c - 1];
  }
  st.insts[C_MAC]++;
  st.insts[C_CTRL] += 4;
  return L + N + TCO - 2 + 4;
}

static void stage(int b, int j) {              // 把第 b 个核第 j 块要用的数据搬进它的便笺
  Core *q = &core[b];
  Block *k = &q->seq[j];
  if (k->co_t != q->last_w) {
    q->wcur ^= 1;
    for (int co = 0; co < TCO; co++)
      for (int ky = 0; ky < KH; ky++)
        for (int kx = 0; kx < KW; kx++)
          for (int ci = 0; ci < TCI; ci++)
            sw[b][q->wcur][IDX_W(co, ky, kx, ci)] = wgt[k->co_t * TCO + co][ky][kx][ci];
    q->wfill[q->wcur] = dma(w_elems, q->wuse[q->wcur]);
    q->last_w = k->co_t;
  }
  k->wb = q->wcur;
  if (k->p_t != q->last_i) {
    q->icur ^= 1;
    int by = (k->p_t / NX) * TP, bx = (k->p_t % NX) * TP;
    for (int y = 0; y < IW; y++)
      for (int xx = 0; xx < IW; xx++)
        for (int ci = 0; ci < TCI; ci++)
          si[b][q->icur][IDX_I(y, xx, ci)] = ifm[by + y][bx + xx][ci];
    q->ifill[q->icur] = dma(i_elems, q->iuse[q->icur]);
    q->last_i = k->p_t;
  }
  k->ib = q->icur;
  q->ocur ^= 1;                                // 整个输入通道维度在一块里，输出块算一遍就完
  q->ob_co[q->ocur] = k->co_t, q->ob_p[q->ocur] = k->p_t;
  q->ofill[q->ocur] = q->ouse[q->ocur];
  k->ob = q->ocur, k->fresh = 1;
}

static void drain(int b, int ob) {             // 算完的一块输出搬回片外
  Core *q = &core[b];
  int by = (q->ob_p[ob] / NX) * TP, bx = (q->ob_p[ob] % NX) * TP;
  for (int y = 0; y < TP; y++)
    for (int xx = 0; xx < TP; xx++)
      for (int co = 0; co < TCO; co++)
        ofm[by + y][bx + xx][q->ob_co[ob] * TCO + co] = so[b][ob][IDX_O(y, xx, co)];
  q->ouse[ob] = dma(o_elems, q->t_mac);
}

static void compute(int b, int j) {            // 第 b 个核算第 j 块
  Core *q = &core[b];
  Block *k = &q->seq[j];
  long ready = mx(mx(q->wfill[k->wb], q->ifill[k->ib]), q->ofill[k->ob]);
  long start = mx(q->t_mac, ready), used = 0;
  q->ib = k->ib, q->ob = k->ob;
  for (int cis = 0; cis < TCI; cis += N)
    for (int ky = 0; ky < KH; ky++)
      for (int kx = 0; kx < KW; kx++) {
        for (int r = 0; r < N; r++)            // 权重从便笺移入阵列，与计算重叠
          for (int c = 0; c < TCO; c++) q->w[r][c] = sw[b][k->wb][IDX_W(c, ky, kx, cis + r)];
        used += stream(q, b, (long)TP * TP, cis, ky, kx, k->fresh && used == 0);
      }
  q->t_mac = start + used;
  q->busy += used;
  q->wuse[k->wb] = q->iuse[k->ib] = q->t_mac;
  drain(b, k->ob);
}

void run(int argc, char **argv) {
  if (argc > 1) K = atoi(argv[1]);
  if (argc > 2) how = argv[2][0];
  if (argc > 3) bw = atoi(argv[3]);
  if (K < 1 || K > KMAX || (how != 'c' && how != 'p') || (how == 'p' && NP % K != 0)) {
    printf("核数只能是 1、2 或 4，划分方式只能是 c 或 p\n");
    exit(2);
  }
  TCO = (how == 'c' && CO / K < N) ? CO / K : N;    // 按输出通道划分时，核数越多每块的通道越少
  NCO = CO / TCO;
  w_elems = (long)TCO * KH * KW * TCI;
  i_elems = (long)IW * IW * TCI;
  o_elems = (long)TCO * TP * TP;
  for (int b = 0; b < K; b++) {
    Core *q = &core[b];
    q->wcur = q->icur = q->ocur = 1;
    q->last_w = q->last_i = -1;
    for (int co_t = 0; co_t < NCO; co_t++)     // 把分块按划分方式分给各核
      for (int p_t = 0; p_t < NP; p_t++)
        if ((how == 'c' ? co_t : p_t) % K == b) q->seq[q->nseq++] = (Block){ co_t, p_t, 0, 0, 0, 0 };
  }
  int most = 0, staged[KMAX] = { 0 };
  for (int b = 0; b < K; b++) most = core[b].nseq > most ? core[b].nseq : most;
  for (int j = 0; j < most; j++)               // 各核交错推进，搬运请求按发出的先后排队
    for (int b = 0; b < K; b++) {
      Core *q = &core[b];
      if (j >= q->nseq) continue;
      while (staged[b] < q->nseq && staged[b] <= j + 1) stage(b, staged[b]++);
      compute(b, j);
    }
  for (int b = 0; b < K; b++) st.span = mx(st.span, core[b].t_mac);
  st.span = mx(st.span, t_dma);
}

void report(void) {
  long slow = 0;
  for (int b = 0; b < K; b++) slow = mx(slow, core[b].busy);
  printf("d5-%d%c-bw%d TCO=%d", K, how, bw, TCO);
  common();
  printf(" moves=%ld dma=%ld mac=%ld peak=%d util=%.3f\n", st.insts[C_DMA], busy_dma, slow,
         K * N * N, (double)st.macs / (double)cycles() / (K * N * N));
}
