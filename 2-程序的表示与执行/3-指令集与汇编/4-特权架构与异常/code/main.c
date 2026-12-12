// 测试驱动，用法为 ./sN 最多执行的指令数 [运行方式] [xR=值 ...] [M[地址]=值 ...] 指令 ...
// 指令是十六进制机器码，从地址 0 开始依次放入存储器。执行结束后打印执行了多少条指令、
// PC、非零的通用寄存器、各步新增的状态，以及地址 0x200 以上的非零存储单元。
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "cpu.h"

uint32_t pc, x[32], mem[MEMWORDS];
int stop;
const char *why = "", *mode = "";

int main(int argc, char **argv) {
  int n = atoi(argv[1]), k = 0, i;
  for (i = 2; i < argc; i++) {
    int r;
    long v;
    if (sscanf(argv[i], "x%d=%ld", &r, &v) == 2) x[r] = (uint32_t)v;
    else if (sscanf(argv[i], "M[%d]=%ld", &r, &v) == 2) MEM(r) = (uint32_t)v;
    else if (strspn(argv[i], "abcdefghijklmnopqrstuvwxyz") == strlen(argv[i]))
      mode = argv[i];                      // 只由小写字母组成的参数给出运行方式
    else mem[k++] = (uint32_t)strtoul(argv[i], 0, 16);
  }
  for (i = 0; i < n && !stop; i++) step();
  printf("insts=%d pc=%u", i, pc);
  if (*why) printf(" stopped=%s", why);
  for (int r = 1; r < 32; r++) if (x[r]) printf(" x%d=%d", r, (int32_t)x[r]);
  dump();
  for (int a = 0x200 / 4; a < MEMWORDS; a++)
    if (mem[a]) printf(" M[%d]=%d", a * 4, (int32_t)mem[a]);
  printf("\n");
  return 0;
}
