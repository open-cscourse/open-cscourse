// 测试驱动，用法为 ./pN 周期数 [xR=值 ...] 指令 ...（指令为十六进制机器码）
// 程序从地址 0 开始放；执行完后打印 PC、非零寄存器、非零数据存储单元和完成的指令条数。
#include <stdio.h>
#include <stdlib.h>
#include "machine.h"

uint32_t pc, x[32], imem[1024], dmem[1024];
long retired;

int main(int argc, char **argv) {
  int n = atoi(argv[1]), k = 0;
  for (int i = 2; i < argc; i++) {
    int r; long v;
    if (sscanf(argv[i], "x%d=%ld", &r, &v) == 2) x[r] = (uint32_t)v;
    else imem[k++] = (uint32_t)strtoul(argv[i], 0, 16);
  }
  for (int i = 0; i < n; i++) step();
  printf("pc=%u", pc);
  for (int r = 1; r < 32; r++) if (x[r]) printf(" x%d=%d", r, (int32_t)x[r]);
  for (int a = 0; a < 1024; a++) if (dmem[a]) printf(" M[%d]=%d", a * 4, (int32_t)dmem[a]);
  printf(" retired=%ld\n", retired);
  return 0;
}
