#include "vm1.h"
#include "common.h"

void saxpy(int n, float a, const float *x, float *y) {
  while (n > 0) {
    int k = vsetvl(n);               // 本轮处理 k 个元素，k 不超过 VLMAX
    vle(0, x);                       // v0 = x[0..k-1]
    vle(1, y);                       // v1 = y[0..k-1]
    vfmacc_vf(1, a, 0);              // v1 = v1 + a * v0
    vse(1, y);
    x += k; y += k; n -= k;          // 指针前进，剩余元素减少
  }
}

int main(void) {
  float x[21], y[21];
  for (int i = 0; i < 21; i++) { x[i] = i; y[i] = 1; }
  saxpy(21, 2.0f, x, y);
  show("y", y, 21);
  printf("vl=");
  for (int i = 0; i < nlog; i++) printf(" %d", vl_log[i]);
  printf("\n");
  return 0;
}
