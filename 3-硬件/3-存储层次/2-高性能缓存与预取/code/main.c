// 测试驱动。用法：./mN 工作负载 [参数]。工作负载有
//   rows n、cols n、matmul n、blocked n b、spm n b：矩阵的遍历与矩阵乘法
//   chase 节点数 步数、strided 次数 步长字节数、sweep 字节数 轮数、vecadd n：其他访存模式
//   shared：两个核共享末级缓存，核 0 反复扫描 160 KiB，核 1 一次扫描 1280 KiB
//   trace：从标准输入读取访存记录，每行形如 “R 0x1040” 或 “W 0x2000”
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "sim.h"
#include "trace.h"

enum { SHARED_LEN = 163840 };
static Access recorded[2][SHARED_LEN];
static int nrecorded[2];

static void record(const Access *a) {
  if (nrecorded[a->core] < SHARED_LEN) recorded[a->core][nrecorded[a->core]++] = *a;
}

// 两个核的访存记录先各自生成，再一个核一次地交替送进模拟器
static void run_shared(void) {
  trace_sink = record;
  trace_core = 0; trace_sweep(0, 160 * 1024, 8);
  trace_core = 1; trace_sweep(0x10000000, 1280 * 1024, 1);
  trace_sink = cache_access;
  for (int i = 0; i < SHARED_LEN; i++) {
    cache_access(&recorded[0][i]);
    cache_access(&recorded[1][i]);
  }
}

int main(int argc, char **argv) {
  const char *w = argc > 1 ? argv[1] : "";
  int x = argc > 2 ? atoi(argv[2]) : 0, y = argc > 3 ? atoi(argv[3]) : 0;
  sim_init();
  if (!strcmp(w, "rows")) trace_rows(x);
  else if (!strcmp(w, "cols")) trace_cols(x);
  else if (!strcmp(w, "matmul")) trace_matmul(x);
  else if (!strcmp(w, "blocked")) trace_blocked(x, y);
  else if (!strcmp(w, "spm")) trace_blocked_spm(x, y);
  else if (!strcmp(w, "chase")) trace_chase(x, y);
  else if (!strcmp(w, "strided")) trace_strided(x, y);
  else if (!strcmp(w, "sweep")) trace_sweep(0, x, y);
  else if (!strcmp(w, "vecadd")) trace_vecadd(x);
  else if (!strcmp(w, "shared")) run_shared();
  else if (!strcmp(w, "trace")) {
    char op; unsigned long addr;
    while (scanf(" %c %lx", &op, &addr) == 2) {
      Access a = { 0, op == 'W', (uint32_t)addr, 0, 0 };
      cache_access(&a);
    }
  } else { fprintf(stderr, "未知的工作负载 %s\n", w); return 1; }
  report();
  return 0;
}
