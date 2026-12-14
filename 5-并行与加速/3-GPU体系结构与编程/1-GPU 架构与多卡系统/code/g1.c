// 第 1 步：按组执行。一组 w 条通道共享一条指令流，一条指令占一个发射槽，
// 整组通道在这一拍上做同一件事。w 取 1 是标量机，取 8 是本机的向量宽度，取 32 是线程束。
#include "simt.h"

static int w = WARP;

// 发射一条指令：发射槽加一，活跃的 act 条通道各算出一个结果。
static void issue(int act) {
  st.insts++;
  st.lane_ops += act;
  st.cycles++;
}

uint32_t refval(long i) { return poly(src(i), THEN_MAD); }

void run(int argc, char **argv) {
  if (argc > 1) w = atoi(argv[1]);
  for (long base = 0; base < N; base += w) {
    int act = (long)w < N - base ? w : (int)(N - base);  // 最后一组可能装不满
    uint32_t x[WARP];
    for (int l = 0; l < act; l++) x[l] = src(base + l);
    issue(act);                                 // 取数：每条通道各取自己那一个元素
    uint32_t v[WARP];
    for (int l = 0; l < act; l++) v[l] = (uint32_t)(2 * THEN_MAD + 1);
    for (int k = THEN_MAD - 1; k >= 0; k--) {   // 15 条乘加，整组通道同时做
      for (int l = 0; l < act; l++) v[l] = v[l] * x[l] + (uint32_t)(2 * k + 1);
      issue(act);
    }
    issue(act);                                 // 回写
    for (int l = 0; l < act; l++) y[base + l] = v[l];
  }
  snprintf(note, sizeof note, "width=%d ops/inst=%.2f", w,
           (double)st.lane_ops / (double)st.insts);
}
