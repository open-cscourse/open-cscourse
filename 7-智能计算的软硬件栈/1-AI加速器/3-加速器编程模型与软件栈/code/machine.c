// 这台机器，以及它的编译器与运行时该做的那部分事。硬件与小节 2 第 5 步完全相同：
// 四个核，每个核一个 16×16 的脉动阵列、一个 16 通道的向量单元和三块便笺，四个核共用
// 一个每周期 16 字节的片外端口。各步只换程序的写法，这个文件一行也不改。
#include <string.h>
#include <stdlib.h>
#include "kernel.h"
#include "runtime.h"

int taskId, taskDim, coreId, coreDim;

typedef struct {
  long now;                  // 这个核发出的指令已经推进到的那一拍
  long io;                   // 它发出的搬运里最晚到位的那一拍
  long busy;                  // 它的运算单元忙着的拍数
  long wready;               // 影子权重寄存器装好的那一拍
  int wcur;                  // 阵列正在用哪一组权重寄存器
  int32_t w[2][N][N], x[N][N], p[N][N];    // 两组权重寄存器，阵列里的输入与部分和
} Core;
static Core core[KMAX];

long core_busy(int b) { return core[b].busy; }

static long mx(long a, long b) { return a > b ? a : b; }

enum { NREQ = 4096 };
static long rq_a[NREQ], rq_b[NREQ];    // 片外端口已经被占用的那些时间段
static int nrq;
static long launch_io;                 // 本次启动发出的搬运里最晚传完的那一拍

// 从 ready 之后最早的一段空闲里给这次搬运留出 dur 拍。各核的请求都到这里排队，
// 先发出的请求先占，相当于一个理想的端口仲裁器。占用的区间按起点排好，首尾相接的合并起来。
static long grant(long ready, long dur) {
  long t = ready;
  int i;
  for (i = 0; i < nrq; i++) {
    if (rq_b[i] <= t) continue;          // 这一段整个在 t 之前
    if (rq_a[i] >= t + dur) break;       // 从 t 开始的空闲放得下
    t = rq_b[i];                         // 撞上了就挪到这一段之后
  }
  if (nrq == NREQ) { printf("端口请求太多\n"); exit(2); }
  for (int k = nrq; k > i; k--) rq_a[k] = rq_a[k - 1], rq_b[k] = rq_b[k - 1];
  rq_a[i] = t, rq_b[i] = t + dur;
  nrq++;
  if (i + 1 < nrq && rq_b[i] == rq_a[i + 1]) {        // 与后一段首尾相接就并起来
    rq_b[i] = rq_b[i + 1];
    for (int m = i + 1; m + 1 < nrq; m++) rq_a[m] = rq_a[m + 1], rq_b[m] = rq_b[m + 1];
    nrq--;
  }
  if (i > 0 && rq_b[i - 1] == rq_a[i]) {              // 与前一段首尾相接也并起来
    rq_b[i - 1] = rq_b[i];
    for (int m = i; m + 1 < nrq; m++) rq_a[m] = rq_a[m + 1], rq_b[m] = rq_b[m + 1];
    nrq--;
  }
  return t;
}

void __memcpy_2d_async(void *dst, long dst_stride, const void *src, long src_stride,
                       long bytes, long segs, Dir dir) {
  Core *q = &core[coreId];
  if (bytes % MEM_BYTES != 0) { printf("搬运的字节数要是端口宽度的倍数\n"); exit(2); }
  long dur = bytes / MEM_BYTES * segs;
  long start = grant(q->now, dur);     // 指令发出之后才占端口
  for (long s = 0; s < segs; s++)
    memcpy((char *)dst + s * dst_stride, (const char *)src + s * src_stride, (size_t)bytes);
  q->io = mx(q->io, start + dur + MEM_LATENCY);
  launch_io = mx(launch_io, start + dur);
  st.insts[C_DMA]++;
  st.cyc[C_DMA] += dur;
  st.bytes += bytes * segs;
  (void)dir;                           // 方向只给人读，这台机器的三块便笺各有自己的端口
}

void __memcpy_async(void *dst, const void *src, long bytes, Dir dir) {
  __memcpy_2d_async(dst, 0, src, 0, bytes, 1, dir);
}

void __memcpy_2d(void *dst, long dst_stride, const void *src, long src_stride,
                 long bytes, long segs, Dir dir) {
  __memcpy_2d_async(dst, dst_stride, src, src_stride, bytes, segs, dir);
  __sync_io();
}

void __memcpy(void *dst, const void *src, long bytes, Dir dir) {
  __memcpy_async(dst, src, bytes, dir);
  __sync_io();
}

void __sync_io(void) {
  Core *q = &core[coreId];
  q->now = mx(q->now, q->io);
}

void __wload_async(const int32_t *base, int stride, int cols) {
  Core *q = &core[coreId];
  int32_t(*w)[N] = q->w[q->wcur ^ 1];  // 移入阵列正在用的那一组之外的那一组
  for (int r = 0; r < N; r++)
    for (int c = 0; c < cols; c++) w[r][c] = base[(long)c * stride + r];
  q->wready = q->now + N;              // 一拍移入一行
  st.insts[C_MEM]++;
  st.cyc[C_MEM] += N;
}

void __wswitch(void) {                 // 等影子寄存器装完，把阵列切换过去
  Core *q = &core[coreId];
  q->now = mx(q->now, q->wready);
  q->wcur ^= 1;
}

void __wload(const int32_t *base, int stride, int cols) {
  __wload_async(base, stride, cols);
  __wswitch();
}

// 矩阵乘加指令：逐拍模拟脉动阵列。第 k 个输入向量在第 k 拍从左边进入第 0 行，它在第 c 列的
// 结果向右走 c 格、向下走 N−1 格，在第 k+N−1+c 拍从底部流出，所以一条指令要跑 L+N+tco−2 拍。
void __mma(int32_t *dst, const int32_t *src, int rows, int cols,
           int row_stride, int vec_stride, int tco, int acc) {
  Core *q = &core[coreId];
  const int32_t(*w)[N] = q->w[q->wcur];
  int32_t(*x)[N] = q->x, (*p)[N] = q->p;
  long L = (long)rows * cols;
  for (long t = 0; t < L + N + tco - 2; t++) {
    for (int r = 0; r < N; r++) {      // 左边注入这一拍进入阵列的输入，第 r 行晚 r 拍
      long k = t - r;
      x[r][0] = (k >= 0 && k < L)
                    ? src[(k / cols) * row_stride + (k % cols) * vec_stride + r]
                    : 0;
    }
    for (int c = 0; c < tco; c++) p[0][c] = 0;
    for (int c = 0; c < tco; c++) {    // 这一拍从底部流出的结果
      long k = t - (N - 1) - c;
      int32_t v = p[N - 1][c] + x[N - 1][c] * w[N - 1][c];
      if (k < 0 || k >= L) continue;   // 填充与排空的那几拍没有结果流出
      if (acc) dst[k * tco + c] += v;
      else dst[k * tco + c] = v;
      st.macs += N;
    }
    for (int r = N - 1; r > 0; r--)    // 部分和各往下走一格
      for (int c = 0; c < tco; c++) p[r][c] = p[r - 1][c] + x[r - 1][c] * w[r - 1][c];
    for (int c = tco - 1; c > 0; c--)  // 输入各往右走一格
      for (int r = 0; r < N; r++) x[r][c] = x[r][c - 1];
  }
  long cyc = L + N + tco - 2 + 4;      // 另外 4 拍是标量单元算地址与推进循环
  q->now += cyc;
  q->busy += cyc;
  st.insts[C_MAC]++;
  st.insts[C_CTRL] += 4;
  st.cyc[C_MAC] += cyc;
}

static void vec_cost(long elems) {
  Core *q = &core[coreId];
  long cyc = (elems + VEC_LANES - 1) / VEC_LANES + VEC_LATENCY;
  q->now += cyc;
  q->busy += cyc;
  st.insts[C_VEC]++;
  st.cyc[C_VEC] += cyc;
}

void __relu(int32_t *dst, const int32_t *src, long n) {
  for (long i = 0; i < n; i++) dst[i] = src[i] > 0 ? src[i] : 0;
  vec_cost(n);
}

void __maxpool(int32_t *dst, const int32_t *src, int h, int w, int c) {
  for (int y = 0; y + 1 < h; y += 2)
    for (int x = 0; x + 1 < w; x += 2)
      for (int ch = 0; ch < c; ch++) {
        int32_t m = src[((long)y * w + x) * c + ch];
        for (int dy = 0; dy < 2; dy++)
          for (int dx = 0; dx < 2; dx++) {
            int32_t v = src[((long)(y + dy) * w + x + dx) * c + ch];
            if (v > m) m = v;
          }
        dst[((long)(y / 2) * (w / 2) + x / 2) * c + ch] = m;
      }
  vec_cost((long)h * w * c);
}

// 以下是主机侧的运行时。
enum { NQUEUE = 4 };
static Queue queue[NQUEUE];
static int nqueue, cursor;
static long last_launch;

long launch_cycles(void) { return last_launch; }

Queue *queue_create(void) {
  if (nqueue == NQUEUE) { printf("队列太多\n"); exit(2); }
  queue[nqueue] = (Queue){ 0 };
  return &queue[nqueue++];
}

// 下发一个核函数：同一个队列里的任务串行，所以它从队列上一个任务完成之后再加上一次下发的
// 开销开始。运行时给这次启动分配 dim.cores 个物理核，再把 dim.tasks 个任务轮流派给它们，
// 任务数多于核数时同一个核就串行地做几个任务。
void launch(void (*kernel)(void *), Dim dim, void *args, Queue *q) {
  if (dim.cores < 1 || dim.cores > KMAX || dim.tasks < 1) {
    printf("任务规模或者核数不对\n");
    exit(2);
  }
  long start = q->done + LAUNCH;
  int base = cursor;
  cursor = (cursor + dim.cores) % KMAX;
  taskDim = dim.tasks;
  coreDim = dim.cores;
  for (int b = 0; b < dim.cores; b++) {
    Core *c = &core[(base + b) % KMAX];
    c->now = mx(c->now, start);
  }
  launch_io = 0;
  long end = start;
  for (int t = 0; t < dim.tasks; t++) {
    taskId = t;
    coreId = (base + t % dim.cores) % KMAX;
    kernel(args);
    end = mx(end, core[coreId].now);
  }
  q->done = mx(end, launch_io);        // 还没写回片外的那些数据也算这次启动的一部分
  last_launch = q->done - start;       // 这次启动在设备上实际执行的周期数
  st.span = mx(st.span, q->done);
}

void queue_sync(Queue *q) { st.span = mx(st.span, q->done); }

Notifier notifier_place(Queue *q) { return q->done; }

void queue_wait(Queue *q, Notifier ev) { q->done = mx(q->done, ev); }

long notifier_elapsed(Notifier a, Notifier b) { return b - a; }
