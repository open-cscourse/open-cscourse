// 第 3 步：把乘法与加法合成一条乘加指令，每一轮少发一条运算指令，中间结果也少舍入一次。
#include "isa.h"

#define W 8

const char *step_name = "fma8";

float dot(int n, const float *x, const float *y) {
  Vec va, vb, acc;
  vclear(acc);
  int i = 0;
  for (; i + W <= n; i += W) {
    vld(va, &x[i], W);
    vld(vb, &y[i], W);
    vfmacc(acc, va, vb, W);              // 相当于 x86 的 vfmadd231ps ymm2, ymm0, ymm1
    ctrl(3);
  }
  float s = vredsum(acc, W);
  for (; i < n; i++) {
    s = fmadd(flw(&x[i]), flw(&y[i]), s);
    ctrl(3);
  }
  return s;
}
