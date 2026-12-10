// 第 4 步：把一条指令完成的乘加次数从 1 提到 16，再提到 16×16。这一步只数指令与周期，
// 假定操作数都已经在片上，片外访存留给第 5 步。参数为 scalar、vector 或 matrix。
#include <string.h>
#include "dlp.h"

enum { N = 16, TP = 7 };     // 运算单元的边长；一条矩阵指令覆盖的输出位置块的边长

static int peak;             // 这一步的机器每周期最多能做的乘加次数
static const char *mode;

static void ctrl(int n) {    // n 条地址计算与循环控制指令
  st.insts[C_CTRL] += n;
  st.cyc[C_CTRL] += n;
}

static int32_t ld(const int32_t *p) {          // 标量访存指令，读一个元素
  st.insts[C_MEM]++;
  st.cyc[C_MEM]++;
  st.bytes += ELEM;
  return *p;
}

static void sd(int32_t *p, int32_t v) {        // 标量访存指令，写一个元素
  st.insts[C_MEM]++;
  st.cyc[C_MEM]++;
  st.bytes += ELEM;
  *p = v;
}

static int32_t mac(int32_t acc, int32_t a, int32_t b) {    // 标量乘加指令
  st.insts[C_MAC]++;
  st.cyc[C_MAC]++;
  st.macs++;
  return acc + a * b;
}

static void scalar(void) {
  for (int co = 0; co < CO; co++)
    for (int yo = 0; yo < HO; yo++)
      for (int xo = 0; xo < WO; xo++) {
        int32_t acc = 0;
        for (int ky = 0; ky < KH; ky++)
          for (int kx = 0; kx < KW; kx++)
            for (int ci = 0; ci < CI; ci++) {
              acc = mac(acc, ld(&ifm[yo + ky][xo + kx][ci]), ld(&wgt[co][ky][kx][ci]));
              ctrl(4);
            }
        sd(&ofm[yo][xo][co], acc);
        ctrl(4);
      }
}

static void vld(int n) {                       // 向量访存指令，读 n 个相邻的元素
  st.insts[C_MEM]++;
  st.cyc[C_MEM]++;
  st.bytes += (long)n * ELEM;
}

// 向量乘加指令：16 个乘法器与一棵加法树，一条指令算出一个 16 维内积并加到 acc 上
static int32_t vmac(int32_t acc, const int32_t *a, const int32_t *b) {
  st.insts[C_MAC]++;
  st.cyc[C_MAC]++;
  st.macs += N;
  for (int i = 0; i < N; i++) acc += a[i] * b[i];
  return acc;
}

static void vector(void) {
  for (int co = 0; co < CO; co++)
    for (int yo = 0; yo < HO; yo++)
      for (int xo = 0; xo < WO; xo++) {
        int32_t acc = 0;
        for (int ky = 0; ky < KH; ky++)
          for (int kx = 0; kx < KW; kx++)
            for (int ci = 0; ci < CI; ci += N) {
              vld(N);                          // 取 16 个输入
              vld(N);                          // 取 16 个权重
              acc = vmac(acc, &ifm[yo + ky][xo + kx][ci], &wgt[co][ky][kx][ci]);
              ctrl(4);
            }
        sd(&ofm[yo][xo][co], acc);
        ctrl(4);
      }
}

static void wload(void) {                      // 装载指令，把 16×16 个权重逐行移入阵列
  st.insts[C_MEM]++;
  st.cyc[C_MEM] += N;
  st.bytes += (long)N * N * ELEM;
}

// 矩阵指令：权重驻留在阵列里，硬件每个周期把一个 16 维输入向量推进去，
// 同时得到 16 个输出通道上的 16×16 次乘加。一条指令覆盖整块输出位置。
static void mma(int y0, int x0, int co0, int ky, int kx, int ci0) {
  st.insts[C_MAC]++;
  st.cyc[C_MAC] += TP * TP;
  st.bytes += (long)TP * TP * N * ELEM;
  for (int yo = y0; yo < y0 + TP; yo++)
    for (int xo = x0; xo < x0 + TP; xo++) {
      const int32_t *in = &ifm[yo + ky][xo + kx][ci0];   // 这一拍推进阵列的输入向量
      int32_t *out = &ofm[yo][xo][co0];                  // 阵列底部的 16 个累加器
      for (int i = 0; i < N; i++)
        for (int c = 0; c < N; c++) {
          out[c] += in[i] * wgt[co0 + c][ky][kx][ci0 + i];
          st.macs++;
        }
    }
}

static void matrix(void) {
  for (int y0 = 0; y0 < HO; y0 += TP)
    for (int x0 = 0; x0 < WO; x0 += TP)
      for (int co0 = 0; co0 < CO; co0 += N)
        for (int ky = 0; ky < KH; ky++)
          for (int kx = 0; kx < KW; kx++)
            for (int ci0 = 0; ci0 < CI; ci0 += N) {
              wload();
              mma(y0, x0, co0, ky, kx, ci0);
              ctrl(4);
            }
}

void run(int argc, char **argv) {
  mode = argc > 1 ? argv[1] : "scalar";
  if (strcmp(mode, "vector") == 0) { peak = N; vector(); }
  else if (strcmp(mode, "matrix") == 0) { peak = N * N; matrix(); }
  else { peak = 1; scalar(); }
}

void report(void) {
  long ins = st.insts[C_MEM] + st.insts[C_MAC] + st.insts[C_CTRL];
  printf("s4-%s macs=%ld cycles=%ld mac/cyc=%.2f peak=%d util=%.3f"
         " inst/mac=%.4f elem/mac=%.4f intensity=%.3f\n",
         mode, st.macs, cycles(), (double)st.macs / (double)cycles(), peak,
         (double)st.macs / (double)cycles() / peak, (double)ins / (double)st.macs,
         (double)st.bytes / ELEM / (double)st.macs, (double)st.macs / (double)st.bytes);
}
