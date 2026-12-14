// 第 4 步：存储体冲突与填充。计算不变，只把 A 换成列主序存放，也就是 BLAS 里的转置形式。
// 为了让全局读仍然合并，一个线程束只能沿着 A 连续的那一维（行号）取 32 个相邻元素，
// 写进共享存储时就成了按列写：32 条通道的字地址相差一个行宽。参数是每行末尾多留几个元素。
#include "cuda.h"

enum { T = 32 };

static long pad;                                      // 共享存储里每行多留几个元素

void mm_tile_t(Arg g) {
  long row = blockIdx.y * T + threadIdx.y;
  long col = blockIdx.x * T + threadIdx.x;
  long sa = T + pad;                                   // sA 的行宽
  uint32_t acc = 0;
  for (long k0 = 0; k0 < g.n; k0 += T) {
    uint32_t a = ld(g.a, (k0 + threadIdx.y) * g.n + blockIdx.y * T + threadIdx.x);
    uint32_t b = ld(g.b, (k0 + threadIdx.y) * g.n + col);
    sh_st(threadIdx.x * sa + threadIdx.y, a);          // sA[i][k]，这一次是按列写
    sh_st(T * sa + threadIdx.y * T + threadIdx.x, b);  // sB[k][j]，仍然按行写
    __syncthreads();
    for (long k = 0; k < T; k++) {
      uint32_t x = sh_ld(threadIdx.y * sa + k);
      uint32_t y = sh_ld(T * sa + k * T + threadIdx.x);
      acc = mad(acc, x, y);
    }
    __syncthreads();
  }
  st(g.c, row * g.n + col, acc);
}

void run(int argc, char **argv) {
  pad = argc > 1 ? atol(argv[1]) : 0;
  dim3 block = { T, T, 1 };
  dim3 grid = { NN / T, NN / T, 1 };
  dev_init(1);                                         // A 按列主序放进显存
  launch(mm_tile_t, grid, block, T * (T + pad) + T * T, dev_arg());
  device_sync();
  snprintf(note + strlen(note), sizeof note - strlen(note), " pad=%ld row=%ld", pad, T + pad);
}
