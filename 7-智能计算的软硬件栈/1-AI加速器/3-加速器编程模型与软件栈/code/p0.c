// 第 0 步：换一种写法。硬件还是小节 2 第 5 步那一台，分块与数据流也还是小节 2 第 3 步
// 搜出来的那一种，只是原来手写的 C 循环换成了一组内建函数，一条内建函数对应硬件的一个动作。
#include "kernel.h"
#include "runtime.h"

enum { TCO = N, TP = 14, TCI = CI };           // 一块里的输出通道数、输出位置块的边长、输入通道数
enum { NCO = CO / TCO, NX = WO / TP, NP = (HO / TP) * NX, IW = TP + KW - 1 };
enum { IBLK = IW * IW * TCI, WBLK = TCO * KH * KW * TCI, OBLK = TP * TP * TCO };

static int32_t nin[IBLK], nwt[WBLK], nout[OBLK];     // 三块便笺上各放一块数据

#define IDX_I(y, x, ci) (((y) * IW + (x)) * TCI + (ci))      // 便笺上一块输入的下标
#define IDX_W(co, ky, kx, ci) ((((co) * KH + (ky)) * KW + (kx)) * TCI + (ci))

static void load_w(int co_t) {                 // 一块权重在片外是连续的，一条搬运指令就够
  __memcpy(nwt, &wgt[co_t * TCO][0][0][0], (long)WBLK * ELEM, GDRAM2WRAM);
}

static void load_i(int p_t) {                  // 一块输入是特征图上的一个窗口，按行搬 IW 段
  int by = (p_t / NX) * TP, bx = (p_t % NX) * TP;
  __memcpy_2d(nin, (long)IW * TCI * ELEM, &ifm[by][bx][0], (long)WP * CI * ELEM,
              (long)IW * TCI * ELEM, IW, GDRAM2NRAM);
}

static void store_o(int co_t, int p_t) {       // 一块输出在片外既不连续也不等距，逐行搬回
  int by = (p_t / NX) * TP, bx = (p_t % NX) * TP;
  for (int y = 0; y < TP; y++)
    __memcpy_2d_async(&ofm[by + y][bx][co_t * TCO], (long)CO * ELEM, &nout[y * TP * TCO],
                      (long)TCO * ELEM, (long)TCO * ELEM, TP, ORAM2GDRAM);
  __sync_io();
}

// 核函数：一块输出的累加全在片上做完，所以输出块的块号一变就把它搬回片外。
// 权重块与输入块的块号没变就不重搬，这与小节 2 第 3 步的 use_w、use_i 是同一回事。
static void conv(void *args) {
  (void)args;
  int last_w = -1, last_i = -1;
  for (int co_t = 0; co_t < NCO; co_t++)
    for (int p_t = 0; p_t < NP; p_t++) {
      if (co_t != last_w) load_w(last_w = co_t);
      if (p_t != last_i) load_i(last_i = p_t);
      for (int cis = 0; cis < TCI; cis += N)               // 一块里的输入通道分 TCI/16 批
        for (int ky = 0; ky < KH; ky++)
          for (int kx = 0; kx < KW; kx++) {
            __wload(&nwt[IDX_W(0, ky, kx, cis)], KH * KW * TCI, TCO);
            __mma(nout, &nin[IDX_I(ky, kx, cis)], TP, TP, IW * TCI, TCI, TCO,
                  !(cis == 0 && ky == 0 && kx == 0));       // 这一块的第一条才是覆盖
          }
      store_o(co_t, p_t);
    }
}

void run(int argc, char **argv) {
  (void)argc, (void)argv;
  Queue *q = queue_create();
  launch(conv, (Dim){ .tasks = 1, .cores = 1 }, NULL, q);   // 一个任务，占一个核
  queue_sync(q);
}

void report(void) {
  printf("p0");
  common();
  printf(" kernel=%ld moves=%ld mma=%ld dma=%ld mac=%ld wload=%ld util=%.3f\n", launch_cycles(),
         st.insts[C_DMA], st.insts[C_MAC], st.cyc[C_DMA], core_busy(0), st.cyc[C_MEM],
         (double)st.macs / (double)launch_cycles() / (N * N));
}
