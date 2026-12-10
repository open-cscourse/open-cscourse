// 测试驱动，用法为 ./sim [-t] [m字节地址=值 ...] 指令 ...（指令为十六进制机器码）。
// 参数 m字节地址=值 用来在运行之前给数据存储器放入初始数据。
// 程序从地址 0 开始放，运行到程序结束、流水线排空为止；
// 然后打印非零寄存器、非零数据存储单元、完成的指令条数和周期数。加 -t 则同时打印流水线视图。
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "machine.h"

uint32_t pc, x[32], imem[1024], dmem[1024], prog_end;
long retired;
int cycle;

int main(int argc, char **argv) {
  int k = 0, trace = 0;
  for (int i = 1; i < argc; i++) {
    long a, v;
    if (!strcmp(argv[i], "-t")) trace = 1;
    else if (sscanf(argv[i], "m%ld=%ld", &a, &v) == 2) DMEM(a) = (uint32_t)v;
    else imem[k++] = (uint32_t)strtoul(argv[i], 0, 16);
  }
  prog_end = 4 * k;
  while (!halted() && cycle < 100000) step();
  if (trace) show_trace();
  for (int r = 1; r < 32; r++) if (reg(r)) printf("x%d=%d ", r, (int32_t)reg(r));
  for (int a = 0; a < 1024; a++) if (dmem[a]) printf("M[%d]=%d ", a * 4, (int32_t)dmem[a]);
  printf("retired=%ld cycles=%d\n", retired, cycle);
  return 0;
}
