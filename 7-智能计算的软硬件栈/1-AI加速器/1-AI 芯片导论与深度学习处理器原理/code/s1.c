// 第 1 步：一台单发射标量处理器。每个周期发出一条指令，访存指令还要等主存把数据送到。
#include "dlp.h"

static int32_t ld(const int32_t *p) {          // 访存指令，从主存读一个元素
  st.insts[C_MEM]++;
  st.cyc[C_MEM] += 1 + MEM_LATENCY;
  st.bytes += ELEM;
  return *p;
}

static void sd(int32_t *p, int32_t v) {        // 访存指令，往主存写一个元素
  st.insts[C_MEM]++;
  st.cyc[C_MEM] += 1 + MEM_LATENCY;
  st.bytes += ELEM;
  *p = v;
}

static int32_t mac(int32_t acc, int32_t a, int32_t b) {   // 乘加指令
  st.insts[C_MAC]++;
  st.cyc[C_MAC] += 1;
  st.macs++;
  return acc + a * b;
}

static void ctrl(int n) {                      // n 条地址计算与循环控制指令
  st.insts[C_CTRL] += n;
  st.cyc[C_CTRL] += n;
}

void run(int argc, char **argv) {
  (void)argc; (void)argv;
  for (int co = 0; co < CO; co++)
    for (int yo = 0; yo < HO; yo++)
      for (int xo = 0; xo < WO; xo++) {
        int32_t acc = 0;
        for (int ky = 0; ky < KH; ky++)
          for (int kx = 0; kx < KW; kx++)
            for (int ci = 0; ci < CI; ci++) {
              int32_t a = ld(&ifm[yo + ky][xo + kx][ci]);
              int32_t w = ld(&wgt[co][ky][kx][ci]);
              acc = mac(acc, a, w);
              ctrl(4);           // 两条指针递增、一条循环变量递增、一条条件跳转
            }
        sd(&ofm[yo][xo][co], acc);
        ctrl(4);                 // 外层三重循环的控制指令，摊到每个输出元素上
      }
}

void report(void) {
  printf("s1");
  common();
  printf(" mem=%ld mac=%ld ctrl=%ld per_mac=%.1f\n", st.cyc[C_MEM], st.cyc[C_MAC],
         st.cyc[C_CTRL], (double)cycles() / (double)st.macs);
}
