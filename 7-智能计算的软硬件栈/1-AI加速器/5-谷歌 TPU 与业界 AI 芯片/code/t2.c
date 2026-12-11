// 第 2 步：三块便笺换成 TPU v1 的那一套存储层次——一块 24 MiB 的统一缓冲区存激活，
// 一组 4 MiB 的 32 位累加器接住阵列流出的部分和，权重从片外权重存储经四级深的队列进阵列。
// 用法为 ./t2 [批量] [片外带宽（字节每周期）] [r 表示激活留在统一缓冲区里]。
#include <string.h>
#include <stdlib.h>
#include "dlp.h"

enum { N = 256, UB = 24 << 20, ACC = 4 << 20, FIFO = 4 };
enum { ACC_ROWS = ACC / (N * ELEM) };          // 4096 行，每行 256 个 32 位累加器
enum { STREAM = ACC_ROWS / 2 };                // 一半留给双缓冲，一条指令最多流过 2048 行
enum { BMAX = 8, ROWS = HO * WO };             // 一张特征图贡献 784 行输入向量

static int32_t ub[UB / ELEM];                  // 统一缓冲区，激活值的输入与输出都放在这里
static int32_t acc[ACC_ROWS][N];               // 累加器，一行对应一个输出位置的 256 个通道
static int32_t w[CI][CO];                      // 阵列里驻留的那一块权重
static int batch = 1, grp, resident;
static long busy_dma, busy_mac, busy_act, active, fill_cyc, shift_cyc, wstall, wbytes;
static long t_dma, t_mac, t_act, prevL = -1;
static long wready[FIFO], wfree[FIFO];
static int wcur = -1;

#define IN(b, y, x, ci) ((((b) * HP + (y)) * WP + (x)) * CI + (ci))
#define OUT(b, y, x, co) (IN(BMAX, 0, 0, 0) + (((b) * HO + (y)) * WO + (x)) * CO + (co))

static long mx(long a, long b) { return a > b ? a : b; }

enum { NREQ = 512 };
static long rq_a[NREQ], rq_b[NREQ];
static int nrq;

static long grant(long ready, long dur) {      // 片外端口的仲裁，与前两步相同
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

// 读权重指令：一块 CI×CO 的权重经队列进入阵列。队列四级深，所以取数可以提前三条指令
// 发出，阵列不必等片外存储；移入阵列的 N 拍由第二组权重寄存器盖住，流式长度短于 N 时露出来。
static long read_weights(int tap) {
  wcur = (wcur + 1) % FIFO;
  wready[wcur] = dma((long)CI * CO, wfree[wcur]);
  wbytes += (long)CI * CO * ELEM;
  for (int r = 0; r < CI; r++)
    for (int c = 0; c < CO; c++) w[r][c] = wgt[c][tap / KW][tap % KW][r];
  return wcur;
}

// 矩阵乘指令：L 行输入向量从统一缓冲区逐拍推进阵列，部分和落进累加器的 L 行里。
static void matmul(int slot, int tap, long r0, long L) {
  long exposed = (prevL < 0 || prevL >= N) ? 0 : N - prevL;
  long base = mx(t_mac, 0), start = mx(base, wready[slot]);
  wstall += start - base;
  int ky = tap / KW, kx = tap % KW;
  for (long r = 0; r < L; r++) {
    long g = r0 + r, b = g / ROWS, y = (g % ROWS) / WO, x = g % WO;
    for (int c = 0; c < CO; c++) {
      int32_t v = 0;
      for (int i = 0; i < CI; i++) v += ub[IN(b, y + ky, x + kx, i)] * w[i][c];
      acc[r][c] += v;
      st.macs += CI;
    }
  }
  st.insts[C_MAC]++;
  active += L;
  fill_cyc += 2 * N - 2;
  shift_cyc += exposed;
  prevL = L;
  t_mac = start + L + 2 * N - 2 + exposed;
  busy_mac += L + 2 * N - 2 + exposed;
  wfree[slot] = t_mac;
}

// 激活指令：累加器的内容经激活流水线回到统一缓冲区，每拍一行 256 个数。
// 本节的层后面没有非线性函数，这条指令只做必要的搬移，周期数与行数相同。
static void activate(long r0, long L) {
  long start = mx(t_act, t_mac);
  for (long r = 0; r < L; r++) {
    long g = r0 + r, b = g / ROWS, y = (g % ROWS) / WO, x = g % WO;
    for (int c = 0; c < CO; c++) ub[OUT(b, y, x, c)] = acc[r][c], acc[r][c] = 0;
  }
  st.insts[C_MAC]++;
  t_act = start + L;
  busy_act += L;
}

void run(int argc, char **argv) {
  if (argc > 1) batch = atoi(argv[1]);
  if (argc > 2) bw = atoi(argv[2]);
  if (argc > 3) resident = argv[3][0] == 'r';
  grp = STREAM / ROWS;                         // 累加器一次装得下几张特征图的部分和
  if (batch < 1 || batch > BMAX || bw < 1) {
    printf("批量要在 1 到 %d 之间\n", BMAX);
    exit(2);
  }
  for (long b = 0; b < batch; b++)             // 整个批量的输入都放得进统一缓冲区
    for (int y = 0; y < HP; y++)
      for (int x = 0; x < WP; x++)
        for (int c = 0; c < CI; c++) ub[IN(b, y, x, c)] = ifm[y][x][c];

  long in_ready[BMAX] = { 0 }, out_at = 0;
  int ngrp = (batch + grp - 1) / grp;
  for (int g = 0; g < ngrp; g++) {             // 一组是累加器装得下的那几张特征图
    long gb = batch - (long)g * grp < grp ? batch - (long)g * grp : grp;
    long r0 = (long)g * grp * ROWS, L = gb * ROWS;
    if (!resident && g == 0) in_ready[0] = dma(gb * HP * WP * CI, 0);       // 先搬第一组的输入
    if (!resident && g + 1 < ngrp) in_ready[g + 1] = dma(gb * HP * WP * CI, 0);   // 预取下一组
    t_mac = mx(t_mac, in_ready[g]);
    for (int tap = 0; tap < KH * KW; tap++) {  // 九块权重各驻留一次，每次流过一整组
      int slot = read_weights(tap);
      matmul(slot, tap, r0, L);
    }
    activate(r0, L);
    if (!resident) out_at = dma(L * CO, t_act);
  }
  for (int y = 0; y < HO; y++)                 // 批量里每一张的结果相同，取第一张来核对
    for (int x = 0; x < WO; x++)
      for (int c = 0; c < CO; c++) ofm[y][x][c] = ub[OUT(0, y, x, c)];
  st.span = mx(mx(t_dma, t_mac), mx(t_act, out_at));
}

void report(void) {
  long peak = (long)N * N;
  printf("t2-%d-%d%s", batch, bw, resident ? "-r" : "");
  common();
  printf(" grp=%d peak=%ld wbytes=%ld wint=%.0f flow=%.3f useful=%.4f dma=%ld mac=%ld"
         " active=%ld fill=%ld shift=%ld wstall=%ld act=%ld roof=%.0f util=%.4f\n",
         grp, peak, wbytes, (double)st.macs / (double)wbytes,
         (double)active / (double)(active + fill_cyc + shift_cyc),
         (double)(CI * CO) / (double)peak, busy_dma, busy_mac, active, fill_cyc, shift_cyc,
         wstall, busy_act, roofline(peak), (double)st.macs / (double)cycles() / (double)peak);
}
