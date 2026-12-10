// 测试驱动，用法为 ./mN 最大周期数 镜像文件 [m=十六进制地址 ...]
// 镜像文件的每一行是“十六进制物理地址 十六进制字”，加载进物理内存后从物理地址 0 开始执行。
// 程序在原地自旋（执行一条跳到自身的 jal）时提前结束。
// 结束后打印 pc、非零寄存器、异常相关的 CSR、翻译统计，以及指定物理地址处的字。
#include <stdio.h>
#include <stdlib.h>
#include "machine.h"

uint32_t pc, x[32], mem[MEM_SIZE / 4];
uint32_t tlb_hits, tlb_misses, walk_reads;

int main(int argc, char **argv) {
  FILE *f = fopen(argv[2], "r");
  unsigned long a, w;
  while (fscanf(f, "%lx %lx", &a, &w) == 2) mem[a / 4] = (uint32_t)w;
  fclose(f);
  for (long i = 0, n = atol(argv[1]); i < n; i++) {
    uint32_t old = pc;
    step();
    if (pc == old) break;
  }
  printf("pc=%u", pc);
  for (int r = 1; r < 32; r++) if (x[r]) printf(" x%d=%d", r, (int32_t)x[r]);
  printf(" mcause=%u mtval=%u hits=%u misses=%u walks=%u", mcause, mtval,
         tlb_hits, tlb_misses, walk_reads);
  for (int i = 3; i < argc; i++)
    if (sscanf(argv[i], "m=%lx", &a) == 1) printf(" M[%#lx]=%u", a, mem[a / 4]);
  printf("\n");
  return 0;
}
