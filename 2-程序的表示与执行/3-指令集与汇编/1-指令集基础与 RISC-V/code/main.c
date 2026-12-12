// 测试驱动，用法为 ./sN 最多执行的指令数 [运行方式] [xR=值 ...] [M[地址]=值 ...] 指令 ...
// 指令是十六进制机器码，从地址 0 开始依次放入存储器。执行结束后打印执行了多少条指令、PC、
// 非零的通用寄存器、各步新增的状态、架构状态的校验和、每条指令的平均耗时，以及 0x300 到
// 0x400 之间非零的存储单元。运行方式给出 trace 时，每执行一条指令就把 PC 与全部寄存器
// 并进 trace 这个校验和，于是两种实现的状态轨迹是否逐位相同，比较这一个数就能看出来。
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include "isa.h"

uint32_t pc, x[32], mem[MEMWORDS];
int stop, nprog;
const char *why = "", *mode = "";

static uint64_t mix(uint64_t h, uint32_t v) { return (h ^ v) * 1099511628211u; }

int main(int argc, char **argv) {
  int n = atoi(argv[1]), i, r;
  long v;
  for (i = 2; i < argc; i++) {
    if (sscanf(argv[i], "x%d=%ld", &r, &v) == 2) x[r] = (uint32_t)v;
    else if (sscanf(argv[i], "M[%d]=%ld", &r, &v) == 2) MEM(r) = (uint32_t)v;
    else if (strspn(argv[i], "abcdefghijklmnopqrstuvwxyz") == strlen(argv[i]))
      mode = argv[i];                      // 只由小写字母组成的参数给出运行方式
    else mem[nprog++] = (uint32_t)strtoul(argv[i], 0, 16);
  }
  int tracing = strcmp(mode, "trace") == 0;
  uint64_t trace = 1469598103934665603u, state = 1469598103934665603u;
  setup();                                 // 第 2 步在这里把源程序翻译成本机指令
  clock_t t0 = clock();
  for (i = 0; i < n && !stop; i++) {
    step();
    if (tracing) {
      trace = mix(trace, pc);
      for (r = 0; r < 32; r++) trace = mix(trace, x[r]);
    }
  }
  double ns = (double)(clock() - t0) / CLOCKS_PER_SEC * 1e9 / (i ? i : 1);
  // 校验和只覆盖寄存器与数据区，不覆盖存放指令的那一段，这样两份不同的指令序列也能比较
  for (r = 1; r < 32; r++) state = mix(state, x[r]);
  for (int a = DATA / 4; a < MEMWORDS; a++) state = mix(state, mem[a]);
  printf("insts=%d pc=%u", i, pc);
  if (*why) printf(" stopped=%s", why);
  for (r = 1; r < 32; r++) if (x[r]) printf(" x%d=%d", r, (int32_t)x[r]);
  dump();
  printf(" state=%016llx", (unsigned long long)state);
  if (tracing) printf(" trace=%016llx", (unsigned long long)trace);
  printf(" ns/inst=%.2f", ns);
  for (int a = DATA / 4; a < 0x400 / 4; a++)
    if (mem[a]) printf(" M[%d]=%d", a * 4, (int32_t)mem[a]);
  printf("\n");
  return 0;
}
