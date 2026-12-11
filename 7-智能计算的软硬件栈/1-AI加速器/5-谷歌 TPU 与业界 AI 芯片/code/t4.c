// 第 4 步：同一台机器按端侧的约束缩小一遍——阵列从 256 边长降到 32，片外带宽从 48 字节
// 每周期降到 4，统一缓冲区与累加器按算力等比缩小。再分别按 32 位和 8 位两种数值计字节数，
// 并试一次算子融合（激活值留在片上，不经片外走一个来回）。
// 用法为 ./t4 <cloud | edge> [数值位宽 8 或 32] [f 表示与前后算子融合]。
#include <string.h>
#include <stdlib.h>
#include "dlp.h"

enum { NMAX = 256, FIFO = 4, ROWS = HO * WO };
enum { UB_CLOUD = 24 << 20, ACC_CLOUD = 4 << 20, UB_EDGE = 512 << 10, ACC_EDGE = 64 << 10 };

static int32_t ub[UB_CLOUD / ELEM];            // 统一缓冲区，端侧配置下只用得到一小部分
static int32_t acc[ACC_CLOUD / (NMAX * ELEM)][NMAX];
static int32_t w[CI][CO];
static int n = NMAX, bits = 32, fuse;
static long ub_bytes = UB_CLOUD, acc_bytes = ACC_CLOUD, stream, ebytes = ELEM;
static long busy_dma, busy_mac, busy_act, active, fill_cyc, wbytes;
static long t_dma, t_mac, t_act;
static long wready[FIFO], wfree[FIFO];
static int wcur = -1;
static const char *conf = "cloud";

#define IN(y, x, ci) (((y) * WP + (x)) * CI + (ci))
#define OUT(y, x, co) (IN(HP, 0, 0) + ((y) * WO + (x)) * CO + (co))

static long mx(long a, long b) { return a > b ? a : b; }

enum { NREQ = 512 };
static long rq_a[NREQ], rq_b[NREQ];
static int nrq;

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

// 搬运指令。量化在这台机器上只减少字节数，不改变阵列的吞吐；真实芯片的 8 位吞吐
// 常常是 16 位的两倍，所以这里算出来的收益是偏保守的。
static long dma(long elems, long free_at) {
  long dur = elems * ebytes / bw;
  long start = grant(free_at, dur);
  t_dma = mx(t_dma, start + dur);
  busy_dma += dur;
  st.insts[C_DMA]++;
  st.bytes += elems * ebytes;
  return start + MEM_LATENCY + dur;
}

static int read_weights(int tap) {              // 一块权重经队列进入阵列
  wcur = (wcur + 1) % FIFO;
  wready[wcur] = dma((long)CI * CO, wfree[wcur]);
  wbytes += (long)CI * CO * ebytes;
  for (int r = 0; r < CI; r++)
    for (int c = 0; c < CO; c++) w[r][c] = wgt[c][tap / KW][tap % KW][r];
  return wcur;
}

static void matmul(int slot, int tap, long r0, long L) {
  long start = mx(mx(t_mac, wready[slot]), 0);
  int ky = tap / KW, kx = tap % KW;
  for (long r = 0; r < L; r++) {
    long y = (r0 + r) / WO, x = (r0 + r) % WO;
    for (int c = 0; c < CO; c++) {
      int32_t v = 0;
      for (int i = 0; i < CI; i++) v += ub[IN(y + ky, x + kx, i)] * w[i][c];
      acc[r][c] += v;
      st.macs += CI;
    }
  }
  st.insts[C_MAC]++;
  active += L;
  fill_cyc += 2 * n - 2;
  t_mac = start + L + 2 * n - 2;
  busy_mac += L + 2 * n - 2;
  wfree[slot] = t_mac;
}

static void activate(long r0, long L) {         // 累加器经激活流水线回到统一缓冲区
  long start = mx(t_act, t_mac);
  for (long r = 0; r < L; r++) {
    long y = (r0 + r) / WO, x = (r0 + r) % WO;
    for (int c = 0; c < CO; c++) ub[OUT(y, x, c)] = acc[r][c], acc[r][c] = 0;
  }
  st.insts[C_MAC]++;
  t_act = start + L;
  busy_act += L;
}

void run(int argc, char **argv) {
  if (argc > 1) conf = argv[1];
  if (argc > 2) bits = atoi(argv[2]);
  if (argc > 3) fuse = argv[3][0] == 'f';
  if (strcmp(conf, "edge") == 0)
    n = 32, bw = 4, ub_bytes = UB_EDGE, acc_bytes = ACC_EDGE;
  else if (strcmp(conf, "cloud") == 0)
    n = NMAX, bw = 48;
  else {
    printf("配置只能是 cloud 或 edge\n");
    exit(2);
  }
  if (bits != 8 && bits != 32) {
    printf("数值位宽只能是 8 或 32\n");
    exit(2);
  }
  ebytes = bits / 8;
  stream = acc_bytes / (n * ELEM) / 2;          // 一半的累加器留给双缓冲
  long need = (long)(HP * WP + ROWS) * CI * ebytes;
  if (need > ub_bytes) {
    printf("统一缓冲区装不下这个层的激活值\n");
    exit(2);
  }
  long chunks = (ROWS + stream - 1) / stream, L = ROWS / chunks;
  if (ROWS % chunks != 0) {
    printf("输出位置的行数要能被段数整除\n");
    exit(2);
  }
  for (int y = 0; y < HP; y++)                  // 输入激活值进统一缓冲区
    for (int x = 0; x < WP; x++)
      for (int c = 0; c < CI; c++) ub[IN(y, x, c)] = ifm[y][x][c];
  long in_at = fuse ? 0 : dma((long)HP * WP * CI, 0), out_at = 0;
  for (long k = 0; k < chunks; k++) {           // 累加器装得下的一段输出位置
    t_mac = mx(t_mac, in_at);
    for (int tap = 0; tap < KH * KW; tap++) matmul(read_weights(tap), tap, k * L, L);
    activate(k * L, L);
    if (!fuse) out_at = dma(L * CO, t_act);     // 不融合时这一段结果要写回片外
  }
  for (int y = 0; y < HO; y++)
    for (int x = 0; x < WO; x++)
      for (int c = 0; c < CO; c++) ofm[y][x][c] = ub[OUT(y, x, c)];
  st.span = mx(mx(t_dma, t_mac), mx(t_act, out_at));
}

void report(void) {
  long peak = (long)n * n, rows = n < CI ? n : CI, cols = n < CO ? n : CO;
  printf("t4-%s-%d%s", conf, bits, fuse ? "-f" : "");
  common();
  printf(" n=%d bw=%d stream=%ld peak=%ld shape=%.4f wbytes=%ld dma=%ld mac=%ld active=%ld"
         " fill=%ld act=%ld roof=%.0f util=%.4f\n",
         n, bw, stream, peak, (double)(rows * cols) / (double)peak, wbytes, busy_dma, busy_mac,
         active, fill_cyc, busy_act, roofline(peak),
         (double)st.macs / (double)cycles() / (double)peak);
}
