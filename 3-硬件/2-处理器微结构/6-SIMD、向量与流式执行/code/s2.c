#include <string.h>
#include "common.h"

typedef float v4sf __attribute__((vector_size(16)));

static inline v4sf vload(const float *p) { v4sf v; memcpy(&v, p, sizeof v); return v; }
static inline void vstore(float *p, v4sf v) { memcpy(p, &v, sizeof v); }

void saxpy(int n, float a, const float *x, float *y) {
  v4sf va = {a, a, a, a};
  int i = 0;
  for (; i + 4 <= n; i += 4)         // 主循环：每次四个元素
    vstore(y + i, va * vload(x + i) + vload(y + i));
  for (; i < n; i++)                 // 尾部循环：处理不足四个的剩余元素
    y[i] = a * x[i] + y[i];
}

int main(void) {
  float x[10], y[10];
  for (int i = 0; i < 10; i++) { x[i] = i; y[i] = 1; }
  saxpy(10, 2.0f, x, y);
  show("y", y, 10);
  return 0;
}
