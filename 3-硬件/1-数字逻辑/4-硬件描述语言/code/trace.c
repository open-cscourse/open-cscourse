// 把 3.2.1 的单周期模拟器（s7.c）包成一个逐周期的踪迹输出程序，
// 用法为 ./trace 程序文件 周期数。程序文件的每一行是一条十六进制的机器码，从地址 0 开始放。
// 每个周期结束后打印 PC 和 x1 到 x31，最后打印非零的数据存储单元，
// 格式与 tb_cpu.v 的输出完全相同。
#include <stdio.h>
#include <stdlib.h>
#include "machine.h"

uint32_t pc, x[32], imem[1024], dmem[1024];

int main(int argc, char **argv) {
  if (argc != 3) return 1;
  FILE *f = fopen(argv[1], "r");
  if (!f) return 1;
  unsigned v;
  for (int k = 0; k < 1024 && fscanf(f, "%x", &v) == 1; k++) imem[k] = v;
  fclose(f);
  for (int n = atoi(argv[2]); n > 0; n--) {
    step();
    printf("%08x", pc);
    for (int r = 1; r < 32; r++) printf(" %08x", x[r]);
    printf("\n");
  }
  for (int a = 0; a < 1024; a++)
    if (dmem[a]) printf("M %d %08x\n", a * 4, dmem[a]);
  return 0;
}
