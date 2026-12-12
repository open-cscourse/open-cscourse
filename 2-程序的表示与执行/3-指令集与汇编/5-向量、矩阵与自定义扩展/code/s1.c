// 第 1 步：把四个元素打包进一个 128 位寄存器，一条指令让四个分道各做一次同样的运算。
#include "isa.h"

#define W 4                              // 128 位的寄存器装得下 4 个 32 位浮点数

const char *step_name = "packed4";

float dot(int n, const float *x, const float *y) {
  Vec va, vb, vp, acc;
  vclear(acc);
  int i = 0;
  for (; i + W <= n; i += W) {           // 主循环，每一轮四个元素
    vld(va, &x[i], W);                   // 相当于 x86 的 movups xmm0, [rsi+rax*4]
    vld(vb, &y[i], W);                   // 相当于 movups xmm1, [rdx+rax*4]
    vmul(vp, va, vb, W);                 // 相当于 mulps xmm0, xmm1
    vadd(acc, acc, vp, W);               // 相当于 addps xmm2, xmm0
    ctrl(3);
  }
  float s = vredsum(acc, W);             // 把四个分道的部分和水平加起来
  for (; i < n; i++) {                   // 尾部循环，剩下的不足四个元素逐个处理
    s = fadd(s, fmul(flw(&x[i]), flw(&y[i])));
    ctrl(3);
  }
  return s;
}
