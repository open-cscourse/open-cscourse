// 第 3 步：用共享存储分块。线程块变成一块 32×32 的输出，每轮由全块分工把 A 和 B 各一块
// 32×32 搬进共享存储，过一道屏障，再从共享存储里把这一块的 32 次乘加做完。每个线程仍然
// 只算一个输出元素，但它读全局存储的次数从 2N 降到 2N/T。
#include "cuda.h"

enum { T = 32 };                                      // 分块边长，正好是一个线程束的宽度

void mm_tile(Arg g) {
  long row = blockIdx.y * T + threadIdx.y;
  long col = blockIdx.x * T + threadIdx.x;
  uint32_t acc = 0;
  for (long k0 = 0; k0 < g.n; k0 += T) {
    uint32_t a = ld(g.a, row * g.n + k0 + threadIdx.x);     // 协作装载，两次都是合并的
    uint32_t b = ld(g.b, (k0 + threadIdx.y) * g.n + col);
    sh_st(threadIdx.y * T + threadIdx.x, a);                // sA[i][k]
    sh_st(T * T + threadIdx.y * T + threadIdx.x, b);        // sB[k][j]
    __syncthreads();                                        // 等全块装完才能开始算
    for (long k = 0; k < T; k++) {
      uint32_t x = sh_ld(threadIdx.y * T + k);               // 束内 32 条通道读同一个字
      uint32_t y = sh_ld(T * T + k * T + threadIdx.x);       // 束内 32 条通道读 32 个存储体
      acc = mad(acc, x, y);
    }
    __syncthreads();                                        // 等全块算完才能覆盖这块共享存储
  }
  st(g.c, row * g.n + col, acc);
}

void run(int argc, char **argv) {
  (void)argc;
  (void)argv;
  dim3 block = { T, T, 1 };
  dim3 grid = { NN / T, NN / T, 1 };
  dev_init(0);
  launch(mm_tile, grid, block, 2 * T * T, dev_arg());
  device_sync();
}
