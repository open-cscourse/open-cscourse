// 测试驱动。用法：./mN [-v]，从标准输入读入各个核的访存序列，每行形如
//   “0 R 0x40”（核 0 读地址 0x40）或 “1 W 0x40 7”（核 1 向地址 0x40 写入 7）。
// 驱动同时维护一份“标准答案”：每次写入之后，任何核再读这个地址都应当读到刚写入的值。
// 加 -v 时打印每次读到的值。
#include <stdio.h>
#include <string.h>
#include "sim.h"

int main(int argc, char **argv) {
  int verbose = argc > 1 && !strcmp(argv[1], "-v");
  static uint32_t expect[MEM_WORDS];       // 标准答案，按访问次序，每个字最后一次写入的值
  long loads = 0, stale = 0;
  int core; char op; unsigned long addr; unsigned value;
  while (scanf("%d %c %lx", &core, &op, &addr) == 3) {
    if (core < 0 || core >= CORES || addr >= 4 * MEM_WORDS) { fprintf(stderr, "核号或地址越界\n"); return 1; }
    if (op == 'W') {
      if (scanf("%u", &value) != 1) return 1;
      core_store(core, (uint32_t)addr, value);
      expect[addr >> 2] = value;
    } else {
      uint32_t got = core_load(core, (uint32_t)addr);
      loads++;
      if (got != expect[addr >> 2]) stale++;
      if (verbose)
      {
        printf("核 %d 读 %#lx 得到 %u", core, addr, got);
        if (got != expect[addr >> 2]) printf("，但最新写入的值是 %u", expect[addr >> 2]);
        printf("\n");
      }
    }
  }
  report();
  printf("loads=%ld stale=%ld\n", loads, stale);
  return 0;
}
