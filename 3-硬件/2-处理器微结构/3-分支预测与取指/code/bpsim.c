// 只看分支记录的预测器评测：bpsim 预测器名 < 记录文件
// 每行一条记录：分支地址、跳转目标、是否跳转（十进制）。预测与训练的顺序与流水线中完全相同。
#include <stdio.h>
#include "bp.h"

int main(int argc, char **argv) {
  if (argc < 2 || !bp_select(argv[1])) return 2;
  unsigned pc, target, taken;
  long n = 0, miss = 0;
  while (scanf("%u %u %u", &pc, &target, &taken) == 3) {
    n++;
    miss += bp->predict(pc, target) != (int)taken;
    bp->update(pc, (int)taken);
  }
  printf("branches=%ld miss=%ld\n", n, miss);
  return 0;
}
