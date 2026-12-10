#include <string.h>
#include "common.h"

typedef float v4sf __attribute__((vector_size(16)));   // 128 位，装下 4 个 float

static inline v4sf vload(const float *p) { v4sf v; memcpy(&v, p, sizeof v); return v; }
static inline void vstore(float *p, v4sf v) { memcpy(p, &v, sizeof v); }

// 只适用于 n 是 4 的倍数的情形
void saxpy(int n, float a, const float *x, float *y) {
  v4sf va = {a, a, a, a};            // 把标量 a 复制到四个分道
  for (int i = 0; i < n; i += 4)
    vstore(y + i, va * vload(x + i) + vload(y + i));   // 一次处理四个元素
}

int main(void) {
  float x[8], y[8];
  for (int i = 0; i < 8; i++) { x[i] = i; y[i] = 1; }
  saxpy(8, 2.0f, x, y);
  show("y", y, 8);
  return 0;
}
