// 第 2 步：脉动阵列的周期级模型。n×n 个处理单元各驻留一个权重，输入从左边逐拍推入、
// 每拍向右走一格，部分和沿列向下走一格并累加，算完的结果从底部流出。
// 用法为 ./d2 [阵列边长] [输出位置块的边长]，例如 ./d2 16 14。操作数都假定已经在片上。
#include <stdlib.h>
#include "dlp.h"

enum { NMAX = 16 };
static int n = 16, TP = 14;            // 阵列边长；一条矩阵指令覆盖的输出位置块的边长
static int32_t w[NMAX][NMAX];          // PE(r, c) 里驻留的权重
static int32_t x[NMAX][NMAX];          // 这一拍进入 PE(r, c) 的输入，下一拍往右走一格
static int32_t p[NMAX][NMAX];          // 这一拍进入 PE(r, c) 的部分和，下一拍往下走一格
static int y0, x0, co0, ky, kx, ci0;   // 当前这条矩阵指令对应的分块位置

// 流进阵列的第 k 个输入向量，对应输出位置块里第 k 个位置上的那个输入窗口。
static const int32_t *vec(long k) {
  return &ifm[y0 + (int)(k / TP) + ky][x0 + (int)(k % TP) + kx][ci0];
}

static void wload(void) {              // 权重装载：n 行权重逐拍移入阵列，占 n 拍
  st.insts[C_MEM]++;
  st.cyc[C_MEM] += n;
  for (int r = 0; r < n; r++)
    for (int c = 0; c < n; c++) w[r][c] = wgt[co0 + c][ky][kx][ci0 + r];
}

// 矩阵指令：把 L 个输入向量逐拍推进阵列。第 k 个向量在第 k 拍从左边进入第 0 行，
// 它在第 c 列的结果要走过 n−1 格向右、n−1 格向下再出阵列，所以在第 k+2n−2 拍流出。
static void stream(long L) {
  st.insts[C_MAC]++;
  for (long t = 0; t < L + 2 * n - 2; t++) {
    for (int r = 0; r < n; r++) {                      // 左边注入这一拍进入阵列的输入
      long k = t - r;                                  // 第 r 行比第 0 行晚 r 拍
      x[r][0] = (k >= 0 && k < L) ? vec(k)[r] : 0;
    }
    for (int c = 0; c < n; c++) p[0][c] = 0;           // 顶行注入的部分和是零
    for (int c = 0; c < n; c++) {                      // 这一拍从底部流出的结果
      long k = t - (n - 1) - c;
      int32_t v = p[n - 1][c] + x[n - 1][c] * w[n - 1][c];
      if (k < 0 || k >= L) continue;                   // 填充与排空的那几拍没有结果流出
      ofm[y0 + (int)(k / TP)][x0 + (int)(k % TP)][co0 + c] += v;
      st.macs += n;                                    // 这个结果归约了一列 n 个乘积
    }
    for (int r = n - 1; r > 0; r--)                    // 部分和各往下走一格
      for (int c = 0; c < n; c++)
        p[r][c] = p[r - 1][c] + x[r - 1][c] * w[r - 1][c];
    for (int c = n - 1; c > 0; c--)                    // 输入各往右走一格
      for (int r = 0; r < n; r++) x[r][c] = x[r][c - 1];
    st.cyc[C_MAC]++;
  }
}

static void ctrl(int k) {
  st.insts[C_CTRL] += k;
  st.cyc[C_CTRL] += k;
}

void run(int argc, char **argv) {
  if (argc > 1) n = atoi(argv[1]);
  if (argc > 2) TP = atoi(argv[2]);
  if (n < 1 || n > NMAX || CI % n != 0 || CO % n != 0 || HO % TP != 0 || WO % TP != 0) {
    printf("阵列边长要能整除通道数，输出位置块的边长要能整除特征图边长\n");
    exit(2);
  }
  for (y0 = 0; y0 < HO; y0 += TP)
    for (x0 = 0; x0 < WO; x0 += TP)
      for (co0 = 0; co0 < CO; co0 += n)
        for (ky = 0; ky < KH; ky++)
          for (kx = 0; kx < KW; kx++)
            for (ci0 = 0; ci0 < CI; ci0 += n) {
              wload();
              stream((long)TP * TP);
              ctrl(4);
            }
}

void report(void) {
  long L = (long)TP * TP;
  printf("d2-%d-%d macs=%ld cycles=%ld mac/cyc=%.2f peak=%d util=%.3f"
         " stream=%ld fill=%d share=%.3f\n",
         n, TP, st.macs, cycles(), (double)st.macs / (double)cycles(), n * n,
         (double)st.macs / (double)cycles() / (n * n), L, 2 * n - 2,
         (double)(2 * n - 2) / (double)(L + 2 * n - 2));
}
