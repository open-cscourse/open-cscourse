#include "vm3.h"
#include "common.h"

// 收集：y[i] += a * x[idx[i]]，x 的访问顺序由 idx 决定。
void gather_saxpy(int n, float a, const float *x, const int *idx, float *y) {
  while (n > 0) {
    int k = vsetvl(n);
    vle_i(0, idx);                   // 整数向量寄存器 vi0 装入索引
    vluxei(0, x, 0);                 // v0[i] = x[vi0[i]]
    vle(1, y);
    vfmacc_vf(1, a, 0);
    vse(1, y);
    idx += k; y += k; n -= k;
  }
}

// 分散：out[idx[i]] = y[i]，把 y 按 idx 给出的位置重新排列。
void scatter(int n, const float *y, const int *idx, float *out) {
  while (n > 0) {
    int k = vsetvl(n);
    vle_i(0, idx);
    vle(1, y);
    vsuxei(1, out, 0);               // out[vi0[i]] = v1[i]
    idx += k; y += k; n -= k;
  }
}

int main(void) {
  float x[10], y[10], out[10];
  int idx[10] = {7, 2, 9, 0, 4, 1, 8, 3, 6, 5};    // 0 到 9 的一个排列
  for (int i = 0; i < 10; i++) { x[i] = 10 * i; y[i] = i; }
  gather_saxpy(10, 2.0f, x, idx, y);
  show("y", y, 10);
  scatter(10, y, idx, out);
  show("out", out, 10);
  return 0;
}
