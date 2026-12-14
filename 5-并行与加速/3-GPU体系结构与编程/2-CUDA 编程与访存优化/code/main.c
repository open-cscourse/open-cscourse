// 各步共用的驱动：跑一遍，把设备算出来的 C 与直接用 C 写的参考实现逐元素比较，再打印统计量。
#include "cuda.h"

int main(int argc, char **argv) {
  note[0] = 0;
  run(argc, argv);
  const uint32_t *c = dev_arg().c;
  long bad = 0;
  for (long i = 0; i < NN; i++)
    for (long j = 0; j < NN; j++) {
      uint32_t acc = 0;
      for (long k = 0; k < NN; k++) acc += ma(i, k) * mb(k, j);
      if (c[i * NN + j] != acc) bad++;
    }
  if (bad) {
    printf("MISMATCH %ld/%d\n", bad, NN * NN);
    return 1;
  }
  printf("macs=%ld insts=%ld cycles=%ld issue=%.3f idle=%ld trans=%ld gld=%ld",
         hw.macs, hw.insts, hw.cycles, (double)hw.insts / (double)hw.cycles, hw.idle,
         hw.trans, hw.gld);
  if (hw.bank_cyc) printf(" bank=%ld", hw.bank_cyc);
  if (note[0]) printf(" %s", note);
  printf("\n");
  return 0;
}
