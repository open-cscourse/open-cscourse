// 测试驱动，用法为 ./bN 周期数 [xR=值 ...] [M地址=值 ...] [bp=预测器名] 指令 ...（指令为十六进制机器码）
// 程序从地址 0 开始放；执行完后打印 PC、非零寄存器、非零数据存储单元和完成的指令条数。
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "machine.h"
#include "bp.h"

uint32_t pc, x[32], imem[1024], dmem[1024];
long retired, ncontrol, nmiss;

int main(int argc, char **argv) {
  int n = atoi(argv[1]), k = 0;
  for (int i = 2; i < argc; i++) {
    int r; long v;
    if (sscanf(argv[i], "x%d=%ld", &r, &v) == 2) x[r] = (uint32_t)v;
    else if (sscanf(argv[i], "M%d=%ld", &r, &v) == 2) dmem[r / 4] = (uint32_t)v;
    else if (!strncmp(argv[i], "bp=", 3)) { if (!bp_select(argv[i] + 3)) return 2; }
    else imem[k++] = (uint32_t)strtoul(argv[i], 0, 16);
  }
  for (int i = 0; i < n; i++) step();
  printf("pc=%u", pc);
  for (int r = 1; r < 32; r++) if (x[r]) printf(" x%d=%d", r, (int32_t)x[r]);
  for (int a = 0; a < 1024; a++) if (dmem[a]) printf(" M[%d]=%d", a * 4, (int32_t)dmem[a]);
  printf(" retired=%ld control=%ld miss=%ld\n", retired, ncontrol, nmiss);
  return 0;
}
