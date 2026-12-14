// 第 1 步：最朴素的矩阵乘。一个线程算一个输出元素，两个操作数都直接读全局存储，
// 不用共享存储也不用屏障。这一版把行下标接在 threadIdx.x 上，于是同一个线程束的 32 条
// 通道落在 A 的 32 个不同的行上。两个参数是线程块的 x 和 y 维，用来扫块大小。
#include "cuda.h"

void mm_naive(Arg g) {
  long row = blockIdx.x * blockDim.x + threadIdx.x;   // 行下标接在 x 上
  long col = blockIdx.y * blockDim.y + threadIdx.y;
  if (row >= g.n || col >= g.n) return;               // 网格向上取整，越界的线程直接退出
  uint32_t acc = 0;
  for (long k = 0; k < g.n; k++) {
    uint32_t a = ld(g.a, row * g.n + k);              // A[row][k]
    uint32_t b = ld(g.b, k * g.n + col);              // B[k][col]
    acc = mad(acc, a, b);
  }
  st(g.c, row * g.n + col, acc);
}

void run(int argc, char **argv) {
  int bx = argc > 1 ? atoi(argv[1]) : 32, by = argc > 2 ? atoi(argv[2]) : 32;
  dim3 block = { bx, by, 1 };
  dim3 grid = { (NN + bx - 1) / bx, (NN + by - 1) / by, 1 };
  dev_init(0);
  launch(mm_naive, grid, block, 0, dev_arg());
  device_sync();
}
