// 第 0 步：小节 1 第 4 步的 16×16 矩阵单元，操作数全部直接来自片外主存。
// 片外端口每周期搬运 MEM_BYTES 个字节，一条指令要等自己的数据搬完才动，各部件不重叠。
#include "dlp.h"

enum { N = 16, TP = 7 };     // 阵列边长；一条矩阵指令覆盖的输出位置块的边长

static void fetch(long bytes) {                // 从片外搬 bytes 个字节，按带宽占用端口
  st.insts[C_MEM]++;
  st.cyc[C_MEM] += bytes / MEM_BYTES;
  st.bytes += bytes;
}

static void ctrl(int n) {                      // n 条地址计算与循环控制指令
  st.insts[C_CTRL] += n;
  st.cyc[C_CTRL] += n;
}

// 矩阵指令：一块 16×16 的权重装进阵列，TP×TP 个输入向量逐拍推进去，
// 每一拍在 16 个输出通道上做 16×16 次乘加。
static void mma(int y0, int x0, int co0, int ky, int kx, int ci0) {
  st.insts[C_MAC]++;
  st.cyc[C_MAC] += TP * TP;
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

void run(int argc, char **argv) {
  (void)argc, (void)argv;
  for (int y0 = 0; y0 < HO; y0 += TP)
    for (int x0 = 0; x0 < WO; x0 += TP)
      for (int co0 = 0; co0 < CO; co0 += N)
        for (int ky = 0; ky < KH; ky++)
          for (int kx = 0; kx < KW; kx++)
            for (int ci0 = 0; ci0 < CI; ci0 += N) {
              fetch((long)N * N * ELEM);           // 一块 16×16 的权重
              fetch((long)TP * TP * N * ELEM);     // 逐拍推进阵列的 49 个输入向量
              fetch((long)TP * TP * N * ELEM);     // 片外的部分和读进阵列底部的累加器
              mma(y0, x0, co0, ky, kx, ci0);
              fetch((long)TP * TP * N * ELEM);     // 算完的部分和再写回片外
              ctrl(4);
            }
}

void report(void) {
  printf("d0");
  common();
  printf(" mem=%ld mac=%ld roof=%.1f util=%.3f\n", st.cyc[C_MEM], st.cyc[C_MAC],
         roofline(N * N), (double)st.macs / (double)cycles() / (N * N));
}
