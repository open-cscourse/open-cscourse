// 测试驱动，用法为 ./tN 周期数 [lat=延迟] [delay=启动延迟] a=机器码 ... b=机器码 ...
// a 开头的指令是第一个线程（核）的程序，放在地址 0；b 开头的是第二个，放在 BASE_B。
// 执行完后打印每个线程的非零寄存器、非零数据存储单元，以及周期和指令的统计。
#include <stdio.h>
#include <stdlib.h>
#include "mt.h"

uint32_t pc[NT], x[NT][32], imem[1024], dmem[1024];
long cycle, retired, done, delay_b;
int nthreads = 1, lat = 8;

int main(int argc, char **argv) {
  int n = atoi(argv[1]), k[NT] = {0, BASE_B / 4};
  for (int i = 2; i < argc; i++) {
    long v;
    if (sscanf(argv[i], "lat=%ld", &v) == 1) lat = (int)v;
    else if (sscanf(argv[i], "delay=%ld", &v) == 1) delay_b = v;
    else if (argv[i][0] == 'a') imem[k[0]++] = (uint32_t)strtoul(argv[i] + 2, 0, 16);
    else if (argv[i][0] == 'b') { imem[k[1]++] = (uint32_t)strtoul(argv[i] + 2, 0, 16); nthreads = 2; }
  }
  pc[1] = BASE_B;
  for (int i = 0; i < n; i++) step();
  for (int t = 0; t < nthreads; t++)
    for (int r = 1; r < 32; r++) if (x[t][r]) printf("t%d.x%d=%d ", t, r, (int32_t)x[t][r]);
  for (int a = 0; a < 1024; a++) if (dmem[a]) printf("M[%d]=%d ", a * 4, (int32_t)dmem[a]);
  printf("retired=%ld done=%ld\n", retired, done);
  return 0;
}
