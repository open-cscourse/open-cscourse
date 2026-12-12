// 第 0 步：标量循环。每个元素都要单独发出装入、运算和循环控制指令。
#include "isa.h"

const char *step_name = "scalar";

float dot(int n, const float *x, const float *y) {
  float acc = 0.0f;
  for (int i = 0; i < n; i++) {
    float a = flw(&x[i]);                // 相当于 RISC-V 的 flw ft0, 0(a1)
    float b = flw(&y[i]);                // 相当于 flw ft1, 0(a2)
    acc = fadd(acc, fmul(a, b));         // 一条 fmul.s 和一条 fadd.s
    ctrl(3);                             // 两个指针各前进一条，再加一条比较并跳转的指令
  }
  return acc;
}
