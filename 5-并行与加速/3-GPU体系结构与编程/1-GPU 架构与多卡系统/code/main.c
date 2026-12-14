// 各步共用的驱动：跑一遍模型机，把结果与直接用 C 写的参考实现逐元素比较，再打印统计量。
#include "simt.h"

Stat st;
uint32_t y[N];
char note[256];

int main(int argc, char **argv) {
  memset(y, 0, sizeof y);
  note[0] = 0;
  run(argc, argv);
  long bad = 0;
  for (long i = 0; i < N; i++)
    if (y[i] != refval(i)) bad++;
  if (bad) {
    printf("MISMATCH %ld/%d\n", bad, N);
    return 1;
  }
  printf("n=%d warps=%d insts=%ld lane_ops=%ld", N, NWARP, st.insts, st.lane_ops);
  if (st.cycles) printf(" cycles=%ld", st.cycles);
  if (st.cycles) printf(" issue=%.3f", (double)st.insts / (double)st.cycles);
  if (st.idle) printf(" idle=%ld", st.idle);
  if (st.trans) printf(" trans=%ld", st.trans);
  if (st.bank_cyc) printf(" bank=%ld", st.bank_cyc);
  if (note[0]) printf(" %s", note);
  printf("\n");
  return 0;
}
