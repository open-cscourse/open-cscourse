// 第 2 步：把宽度加到 8 个元素。循环的形状一点没变，变的是寄存器的名字和指令的名字。
#include "isa.h"

#define W 8                              // 256 位的寄存器装得下 8 个 32 位浮点数

const char *step_name = "packed8";

float dot(int n, const float *x, const float *y) {
  Vec va, vb, vp, acc;
  vclear(acc);
  int i = 0;
  for (; i + W <= n; i += W) {           // 主循环，每一轮八个元素
    vld(va, &x[i], W);                   // 相当于 x86 的 vmovups ymm0, [rsi+rax*4]
    vld(vb, &y[i], W);                   // 相当于 vmovups ymm1, [rdx+rax*4]
    vmul(vp, va, vb, W);                 // 相当于 vmulps ymm0, ymm0, ymm1
    vadd(acc, acc, vp, W);               // 相当于 vaddps ymm2, ymm2, ymm0
    ctrl(3);
  }
  float s = vredsum(acc, W);             // 八个分道要走三步才归约成一个数
  for (; i < n; i++) {
    s = fadd(s, fmul(flw(&x[i]), flw(&y[i])));
    ctrl(3);
  }
  return s;
}
