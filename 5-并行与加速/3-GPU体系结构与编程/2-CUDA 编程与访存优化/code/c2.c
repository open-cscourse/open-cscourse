// 第 2 步：合并访存。算法、线程数、工作量与第 1 步一字不差，只把行列两个下标换了一下
// 接法：行接在 threadIdx.y 上，列接在 threadIdx.x 上。于是同一个线程束的 32 条通道
// 读 A 的同一个元素、读 B 的 32 个相邻元素。参数同样是线程块的 x 和 y 维。
#include "cuda.h"

void mm_coal(Arg g) {
  long row = blockIdx.y * blockDim.y + threadIdx.y;   // 行下标改接在 y 上
  long col = blockIdx.x * blockDim.x + threadIdx.x;   // 列下标改接在 x 上
  if (row >= g.n || col >= g.n) return;
  uint32_t acc = 0;
  for (long k = 0; k < g.n; k++) {
    uint32_t a = ld(g.a, row * g.n + k);              // 束内 32 条通道读同一个地址
    uint32_t b = ld(g.b, k * g.n + col);              // 束内 32 条通道读 32 个相邻地址
    acc = mad(acc, a, b);
  }
  st(g.c, row * g.n + col, acc);
}

void run(int argc, char **argv) {
  int bx = argc > 1 ? atoi(argv[1]) : 32, by = argc > 2 ? atoi(argv[2]) : 32;
  dim3 block = { bx, by, 1 };
  dim3 grid = { (NN + bx - 1) / bx, (NN + by - 1) / by, 1 };
  dev_init(0);
  launch(mm_coal, grid, block, 0, dev_arg());
  device_sync();
}
