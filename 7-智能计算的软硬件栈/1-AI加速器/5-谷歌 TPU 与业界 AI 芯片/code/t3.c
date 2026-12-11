// 第 3 步：把前一步那些函数调用换成一张指令表。五种粗粒度指令、没有缓存也没有乱序，
// 时序由编译器在编译期排好：schedule() 先按代价模型算出每条指令的起止拍，execute() 再
// 真正执行一遍，两者报出的总拍数应当逐拍相同。用法为 ./t3 [一次装入晚到的拍数]。
#include <string.h>
#include <stdlib.h>
#include "dlp.h"

enum { N = 256, UB = 24 << 20, ACC = 4 << 20, FIFO = 4 };
enum { ACC_ROWS = ACC / (N * ELEM), STREAM = ACC_ROWS / 2, ROWS = HO * WO };
enum { BATCH = 2, NINS = 1 + KH * KW * 2 + 2 };    // 一组两张特征图，一共 21 条指令

static int32_t ub[UB / ELEM];
static int32_t acc[ACC_ROWS][N];
static int32_t w[CI][CO];
static long jitter;

#define IN(b, y, x, ci) ((((b) * HP + (y)) * WP + (x)) * CI + (ci))
#define OUT(b, y, x, co) (IN(BATCH, 0, 0, 0) + (((b) * HO + (y)) * WO + (x)) * CO + (co))

// 五种指令，与 TPU v1 指令集里承担工作的那五条对应。elems 是要搬运的元素个数，
// rows 是要流过阵列或激活流水线的行数，tap 指出用的是哪一块权重。
enum { RHM, RW, MM, ACT, WHM };
static const char *opname[] = { "读主机内存", "读权重", "矩阵乘", "激活", "写主机内存" };
typedef struct { int op, tap, slot; long elems, rows, start, end; } Ins;
static Ins prog[NINS];
static int nins;

static long mx(long a, long b) { return a > b ? a : b; }
static void emit(int op, int tap, long elems, long rows) {
  prog[nins++] = (Ins){ op, tap, tap % FIFO, elems, rows, 0, 0 };
}

// 代价模型：搬运按字节数除以带宽，矩阵乘是 L+2n−2 拍，激活每拍一行。
static long cost(const Ins *s) {
  switch (s->op) {
    case RHM: case RW: case WHM: return s->elems * ELEM / bw;
    case MM: return s->rows + 2 * N - 2;
    default: return s->rows;
  }
}

// 编译期的排程：三个部件各有一条时间线，指令按程序顺序占用自己的部件，
// 并等它依赖的数据就绪。没有缓存、没有乱序，所以这张表就是机器的真实时序。
static long schedule(void) {
  long port = 0, mac = 0, act = 0, in_at = 0, out_at = 0, wat[FIFO] = { 0 }, wuse[FIFO] = { 0 };
  for (int i = 0; i < nins; i++) {
    Ins *s = &prog[i];
    long dur = cost(s), dep = 0, res = 0;
    if (s->op == RHM) res = port;
    if (s->op == RW) res = mx(port, wuse[s->slot]);
    if (s->op == MM) res = mac, dep = mx(in_at, wat[s->slot]);
    if (s->op == ACT) res = act, dep = mac;
    if (s->op == WHM) res = port, dep = act;
    s->start = mx(res, dep);
    s->end = s->start + dur;
    if (s->op == RHM) port = s->end, in_at = s->end + MEM_LATENCY;
    if (s->op == RW) port = s->end, wat[s->slot] = s->end + MEM_LATENCY;
    if (s->op == MM) mac = s->end, wuse[s->slot] = s->end;
    if (s->op == ACT) act = s->end;
    if (s->op == WHM) port = s->end, out_at = s->end;
  }
  return mx(mx(port, mac), mx(act, out_at));
}

// 运行时：同一张指令表真正执行一遍。每条指令只在它要用的部件空闲、它依赖的数据到位时
// 开始，硬件不会调整次序，所以一次装入晚到多少拍，整条流水线就整体推后多少拍。
static long execute(void) {
  long port = 0, mac = 0, act = 0, in_at = 0, out_at = 0, wat[FIFO] = { 0 }, wuse[FIFO] = { 0 };
  for (int i = 0; i < nins; i++) {
    Ins *s = &prog[i];
    long dur = cost(s), dep = 0, res = 0;
    switch (s->op) {
      case RHM:
        res = port;
        for (int b = 0; b < BATCH; b++)        // 一组特征图搬进统一缓冲区
          for (int y = 0; y < HP; y++)
            for (int x = 0; x < WP; x++)
              for (int c = 0; c < CI; c++) ub[IN(b, y, x, c)] = ifm[y][x][c];
        break;
      case RW:
        res = mx(port, wuse[s->slot]);
        break;
      case MM:
        res = mac, dep = mx(in_at, wat[s->slot]);
        for (int r = 0; r < CI; r++)           // 这一块权重移入阵列，被 2n−2 拍的填充盖住
          for (int c = 0; c < CO; c++) w[r][c] = wgt[c][s->tap / KW][s->tap % KW][r];
        for (long r = 0; r < s->rows; r++) {
          long b = r / ROWS, y = (r % ROWS) / WO, x = r % WO;
          for (int c = 0; c < CO; c++) {
            int32_t v = 0;
            for (int i2 = 0; i2 < CI; i2++)
              v += ub[IN(b, y + s->tap / KW, x + s->tap % KW, i2)] * w[i2][c];
            acc[r][c] += v;
            st.macs += CI;
          }
        }
        break;
      case ACT:
        res = act, dep = mac;
        for (long r = 0; r < s->rows; r++) {
          long b = r / ROWS, y = (r % ROWS) / WO, x = r % WO;
          for (int c = 0; c < CO; c++) ub[OUT(b, y, x, c)] = acc[r][c];
        }
        break;
      default:
        res = port, dep = act;
        for (int y = 0; y < HO; y++)           // 批量里每一张的结果相同，取第一张来核对
          for (int x = 0; x < WO; x++)
            for (int c = 0; c < CO; c++) ofm[y][x][c] = ub[OUT(0, y, x, c)];
    }
    long start = mx(res, dep), end = start + dur;
    if (s->op == RHM) port = end, in_at = end + MEM_LATENCY + jitter;   // 这一次装入晚到了
    if (s->op == RW) port = end, wat[s->slot] = end + MEM_LATENCY;
    if (s->op == MM) mac = end, wuse[s->slot] = end;
    if (s->op == ACT) act = end;
    if (s->op == WHM) port = end, out_at = end;
    if (s->op != RHM && s->op != RW) st.insts[C_MAC]++;
    else st.insts[C_DMA]++;
    if (s->op != MM && s->op != ACT) st.bytes += s->elems * ELEM;
  }
  return mx(mx(port, mac), mx(act, out_at));
}

static long predicted;

void run(int argc, char **argv) {
  if (argc > 1) jitter = atol(argv[1]);
  bw = 48;                                     // 与 TPU v1 自己的算力带宽比相当的那一档
  if ((long)BATCH * ROWS > STREAM) {
    printf("累加器装不下这一组的部分和\n");
    exit(2);
  }
  emit(RHM, 0, (long)BATCH * HP * WP * CI, 0);          // 把这一组的输入搬进统一缓冲区
  for (int tap = 0; tap < KH * KW; tap++) {
    emit(RW, tap, (long)CI * CO, 0);                    // 一块权重经队列进阵列
    emit(MM, tap, 0, (long)BATCH * ROWS);               // 这一组的全部行流过阵列
  }
  emit(ACT, 0, 0, (long)BATCH * ROWS);                  // 累加器经激活流水线回到缓冲区
  emit(WHM, 0, (long)BATCH * ROWS * CO, 0);             // 结果写回主机内存
  predicted = schedule();
  st.span = execute();
}

void report(void) {
  long peak = (long)N * N;
  printf("t3-%ld", jitter);
  common();
  printf(" insts=%d predicted=%ld ctrl=%ld cpi=%.0f util=%.4f\n", nins, predicted,
         st.insts[C_CTRL], (double)cycles() / (double)nins,
         (double)st.macs / (double)cycles() / (double)peak);
  for (int i = 0; i < nins && jitter == 0; i++)
    printf("  %-12s start=%-6ld end=%-6ld\n", opname[prog[i].op], prog[i].start, prog[i].end);
}
