// 第 2 步：把八条普通的共享存储读换成一条片段装载指令。计算一个字不改，改的只是操作数
// 怎么从共享存储走到各条通道的寄存器里：一条指令读走整块 16×16，跨通道的分发由硬件做。
// 第一个参数是 sB 每行多留几个元素，行宽 32 时 B 的片段装载会撞存储体，加 2 就散开；
// 第二个参数给 1 时跳过尾声的重排，让每条通道把自己手里的八个元素直接写回全局存储。
#include "tc.h"

enum { WN = 2, BM = 2 * MT, BN = WN * MT, BK = MT };
enum { NT = BM / MT * WN * WARP };
enum { VA = BM * BK / NT, VB = BK * BN / NT };

static long sa_off, sb_off, sb, direct;                // sb 是 sB 的行宽

void mm_ldm(Arg g) {
  long row0 = blockIdx.y * BM, col0 = blockIdx.x * BN;
  long tid = threadIdx.y * blockDim.x + threadIdx.x;
  long w = tid / WARP, wm = w / WN * MT, wn = w % WN * MT;
  Frag acc = {{0}};
  for (long k0 = 0; k0 < g.n; k0 += BK) {
    uint32_t va[VA], vb[VB];
    for (long t = 0; t < VA; t++) {
      long e = tid + t * NT;
      va[t] = ld(g.a, (row0 + e / BK) * g.n + k0 + e % BK);
    }
    for (long t = 0; t < VB; t++) {
      long e = tid + t * NT;
      vb[t] = ld(g.b, (k0 + e / BN) * g.n + col0 + e % BN);
    }
    for (long t = 0; t < VA; t++) sh_st(sa_off + tid + t * NT, va[t]);
    for (long t = 0; t < VB; t++) {
      long e = tid + t * NT;
      sh_st(sb_off + e / BN * sb + e % BN, vb[t]);
    }
    __syncthreads();
    Frag fa = ldm_a(sa_off + wm * BK, BK);             // 一条指令装走 A 的一块 16×16
    Frag fb = ldm_b(sb_off + wn, sb);                  // 一条指令装走 B 的一块 16×16
    mma(&acc, &fa, &fb);
    __syncthreads();
  }
  for (int s = 0; s < 8; s++) {                        // 尾声：片段先经共享存储重排
    int r, c;
    frag_pos_a(lane(), s, &r, &c);
    if (direct) st(g.c, (row0 + wm + r) * g.n + col0 + wn + c, acc.x[s]);
    else sh_st((wm + r) * BN + wn + c, acc.x[s]);
  }
  if (direct) return;
  __syncthreads();
  for (long e = tid; e < BM * BN; e += NT)             // 再合并写回全局存储
    st(g.c, (row0 + e / BN) * g.n + col0 + e % BN, sh_ld(e));
}

void run(int argc, char **argv) {
  long pad = argc > 1 ? atol(argv[1]) : 0;
  direct = argc > 2 ? atol(argv[2]) : 0;
  sa_off = 0;
  sb_off = BM * BK;
  sb = BN + pad;
  dim3 block = { WARP, NT / WARP, 1 };
  dim3 grid = { NN / BN, NN / BM, 1 };
  dev_init();
  launch(mm_ldm, grid, block, BM * BK + BK * sb, dev_arg());
  device_sync();
  snprintf(note + strlen(note), sizeof note - strlen(note), " pad=%ld direct=%ld", pad, direct);
}
