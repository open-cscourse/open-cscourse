#include "common.h"

void saxpy(int n, float a, const float *x, float *y) {
  for (int i = 0; i < n; i++)
    y[i] = a * x[i] + y[i];          // 每次迭代处理一个元素
}

int main(void) {
  float x[10], y[10];
  for (int i = 0; i < 10; i++) { x[i] = i; y[i] = 1; }
  saxpy(10, 2.0f, x, y);
  show("y", y, 10);
  return 0;
}
