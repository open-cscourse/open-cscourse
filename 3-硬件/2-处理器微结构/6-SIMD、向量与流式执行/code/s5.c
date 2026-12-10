#include "vm3.h"
#include "common.h"

// 对应的标量循环：if (x[i] > 0) y[i] += a * x[i];
void saxpy_pos(int n, float a, const float *x, float *y) {
  while (n > 0) {
    int k = vsetvl(n);
    vle(0, x);
    vle(1, y);
    vmfgt_vf(0, 0.0f);               // 掩码：x[i] > 0 的位置为 1
    vfmacc_vf_m(1, a, 0);            // 只有掩码为 1 的元素被更新
    vse(1, y);
    x += k; y += k; n -= k;
  }
}

int main(void) {
  float x[10] = {3, -1, 4, -1, 5, -9, 2, -6, 5, 3}, y[10];
  for (int i = 0; i < 10; i++) y[i] = 1;
  saxpy_pos(10, 2.0f, x, y);
  show("y", y, 10);
  return 0;
}
