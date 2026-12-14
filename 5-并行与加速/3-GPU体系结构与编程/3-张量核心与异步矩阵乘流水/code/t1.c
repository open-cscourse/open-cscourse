// 第 1 步：把 5.3.2 分块版内层的 32 次标量乘加换成一条矩阵乘累加指令。分块的结构一点没动，
// 每个线程块仍然负责一块 32×32 的输出、每轮把 A 和 B 各一块搬进共享存储，变的只是算的方式：
// 块里的四个线程束各领一块 16×16 的输出，各自把操作数拼成片段，一条指令算完 4096 次乘加。
// 这一步还没有片段装载指令，片段只能用八条普通的共享存储读一个元素一个元素地拼。
#include "tc.h"

enum { WN = 2, BM = 2 * MT, BN = WN * MT, BK = MT };   // 块的输出分块 32×32，K 方向一次 16
enum { NT = BM / MT * WN * WARP, SB = BN + 2 };        // 块内 128 个线程；sB 的行宽加 2
enum { VA = BM * BK / NT, VB = BK * BN / NT };         // 每个线程在一轮里搬几个元素

static long sa_off, sb_off;                            // 两块分块在共享存储里的起点

static Frag frag_a(long base, long stride) {           // 八条读拼出 A 的片段
  Frag f;
  for (int s = 0; s < 8; s++) {
    int r, c;
    frag_pos_a(lane(), s, &r, &c);
    f.x[s] = sh_ld(base + (long)r * stride + c);
  }
  return f;
}

static Frag frag_b(long base, long stride) {           // 八条读拼出 B 的片段
  Frag f;
  for (int s = 0; s < 8; s++) {
    int r, c;
    frag_pos_b(lane(), s, &r, &c);
    f.x[s] = sh_ld(base + (long)r * stride + c);
  }
  return f;
}

void mm_mma(Arg g) {
  long row0 = blockIdx.y * BM, col0 = blockIdx.x * BN;
  long tid = threadIdx.y * blockDim.x + threadIdx.x;
  long w = tid / WARP, wm = w / WN * MT, wn = w % WN * MT;
  Frag acc = {{0}};
  for (long k0 = 0; k0 < g.n; k0 += BK) {
    uint32_t va[VA], vb[VB];
    for (long t = 0; t < VA; t++) {                    // 先把两块一起取进寄存器，
      long e = tid + t * NT;                           // 取数延迟因此只暴露一次
      va[t] = ld(g.a, (row0 + e / BK) * g.n + k0 + e % BK);
    }
    for (long t = 0; t < VB; t++) {
      long e = tid + t * NT;
      vb[t] = ld(g.b, (k0 + e / BN) * g.n + col0 + e % BN);
    }
    for (long t = 0; t < VA; t++) sh_st(sa_off + tid + t * NT, va[t]);
    for (long t = 0; t < VB; t++) {                    // sB 的行宽是 SB，要按行换算
      long e = tid + t * NT;
      sh_st(sb_off + e / BN * SB + e % BN, vb[t]);
    }
    __syncthreads();                                   // 等全块装完才能拼片段
    Frag fa = frag_a(sa_off + wm * BK, BK);
    Frag fb = frag_b(sb_off + wn, SB);
    mma(&acc, &fa, &fb);
    __syncthreads();                                   // 等全块算完才能覆盖这两块
  }
  for (int s = 0; s < 8; s++) {                        // 尾声：片段先经共享存储重排
    int r, c;
    frag_pos_a(lane(), s, &r, &c);
    sh_st((wm + r) * BN + wn + c, acc.x[s]);
  }
  __syncthreads();
  for (long e = tid; e < BM * BN; e += NT)             // 再合并写回全局存储
    st(g.c, (row0 + e / BN) * g.n + col0 + e % BN, sh_ld(e));
}

void run(int argc, char **argv) {
  (void)argc;
  (void)argv;
  sa_off = 0;
  sb_off = BM * BK;
  dim3 block = { WARP, NT / WARP, 1 };
  dim3 grid = { NN / BN, NN / BM, 1 };
  dev_init();
  launch(mm_mma, grid, block, BM * BK + BK * SB, dev_arg());
  device_sync();
}
