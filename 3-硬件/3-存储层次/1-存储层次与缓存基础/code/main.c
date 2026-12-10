// 测试驱动。用法：./cN 工作负载 [参数]。工作负载有
//   rows n、cols n、matmul n、blocked n b：由 trace.c 生成访存记录
//   trace：从标准输入读取访存记录，每行形如 “R 0x1040” 或 “W 0x2000”
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "sim.h"
#include "trace.h"

int main(int argc, char **argv) {
  const char *w = argc > 1 ? argv[1] : "";
  int n = argc > 2 ? atoi(argv[2]) : 0, b = argc > 3 ? atoi(argv[3]) : 0;
  if (!strcmp(w, "rows")) trace_rows(n);
  else if (!strcmp(w, "cols")) trace_cols(n);
  else if (!strcmp(w, "matmul")) trace_matmul(n);
  else if (!strcmp(w, "blocked")) trace_blocked(n, b);
  else if (!strcmp(w, "trace")) {
    char op; unsigned long addr;
    while (scanf(" %c %lx", &op, &addr) == 2) cache_access(op == 'W', (uint32_t)addr);
  } else { fprintf(stderr, "未知的工作负载 %s\n", w); return 1; }
  report();
  return 0;
}
