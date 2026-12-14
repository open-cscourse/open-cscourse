// 第 3 步：双缓冲。共享存储里给 A、B 各开两份，算第 j 块的时候把第 j+1 块取进寄存器、写进
// 另一份，算完过一道屏障换手，一轮里的屏障也由两道减成一道。第一个参数是开几份，给 1 就
// 退回一份轮流用的写法；第二个参数是向硬件要多少字共享存储，用来单独看常驻块数的影响。
#include "tc.h"

enum { WN = 2, BM = 2 * MT, BN = WN * MT, BK = MT, NK = NN / BK };
enum { NT = BM / MT * WN * WARP, TILE = BM * BK + BK * BN };
enum { VA = BM * BK / NT, VB = BK * BN / NT };

static long nbuf;                                      // 共享存储里开几份分块

void mm_pipe(Arg g) {
  long row0 = blockIdx.y * BM, col0 = blockIdx.x * BN;
  long tid = threadIdx.y * blockDim.x + threadIdx.x;
  long w = tid / WARP, wm = w / WN * MT, wn = w % WN * MT;
  uint32_t va[VA], vb[VB];
  Frag acc = {{0}};
  for (long t = 0; t < VA; t++)                        // 先把第 0 块取进寄存器
    va[t] = ld(g.a, (row0 + (tid + t * NT) / BK) * g.n + (tid + t * NT) % BK);
  for (long t = 0; t < VB; t++)
    vb[t] = ld(g.b, ((tid + t * NT) / BN) * g.n + col0 + (tid + t * NT) % BN);
  for (long j = 0; j < NK; j++) {
    long cur = j % nbuf * TILE;                        // 这一轮用哪一份
    for (long t = 0; t < VA; t++) sh_st(cur + tid + t * NT, va[t]);
    for (long t = 0; t < VB; t++) sh_st(cur + BM * BK + tid + t * NT, vb[t]);
    __syncthreads();                                   // 等全块把这一份装完
    if (j + 1 < NK) {                                  // 下一块的取数与这一块的计算重叠
      long k1 = (j + 1) * BK;
      for (long t = 0; t < VA; t++) {
        long e = tid + t * NT;
        va[t] = ld(g.a, (row0 + e / BK) * g.n + k1 + e % BK);
      }
      for (long t = 0; t < VB; t++) {
        long e = tid + t * NT;
        vb[t] = ld(g.b, (k1 + e / BN) * g.n + col0 + e % BN);
      }
    }
    Frag fa = ldm_a(cur + wm * BK, BK);
    Frag fb = ldm_b(cur + BM * BK + wn, BN);
    mma(&acc, &fa, &fb);
    if (nbuf == 1) __syncthreads();                    // 只有一份时，算完才能覆盖它
  }
  __syncthreads();
  for (int s = 0; s < 8; s++) {
    int r, c;
    frag_pos_a(lane(), s, &r, &c);
    sh_st((wm + r) * BN + wn + c, acc.x[s]);
  }
  __syncthreads();
  for (long e = tid; e < BM * BN; e += NT)
    st(g.c, (row0 + e / BN) * g.n + col0 + e % BN, sh_ld(e));
}

void run(int argc, char **argv) {
  nbuf = argc > 1 ? atol(argv[1]) : 2;
  dim3 block = { WARP, NT / WARP, 1 };
  dim3 grid = { NN / BN, NN / BM, 1 };
  dev_init();
  long want = argc > 2 ? atol(argv[2]) : 2 * TILE;    // 默认两种都占住两份的容量
  launch(mm_pipe, grid, block, want < 2 * TILE ? 2 * TILE : want, dev_arg());
  device_sync();
  snprintf(note + strlen(note), sizeof note - strlen(note), " nbuf=%ld", nbuf);
}
