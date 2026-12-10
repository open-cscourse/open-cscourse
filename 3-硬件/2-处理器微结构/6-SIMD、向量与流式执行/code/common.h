// 各个程序共用的输出函数：把数组打印成一行，便于 test.py 检查。
#include <stdio.h>

static inline void show(const char *name, const float *p, int n) {
  printf("%s=", name);
  for (int i = 0; i < n; i++) printf(" %g", p[i]);
  printf("\n");
}
