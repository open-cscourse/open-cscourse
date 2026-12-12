// 第 4 步：宽度不写进指令。每一轮先问硬件这一轮能做多少个元素，再按它回答的个数去做。
#include "isa.h"

extern int vlmax;                        // 硬件的向量寄存器装得下多少个元素，程序并不知道

static int vl;                           // 向量长度寄存器，由 vsetvl 写入

const char *step_name = "vla";

// vsetvl 告诉硬件还剩 avl 个元素要处理，硬件把这一轮实际处理的个数写进向量长度寄存器。
static int vsetvl(int avl) {
  st.insts[C_CFG]++;
  vl = avl < vlmax ? avl : vlmax;
  return vl;
}

// 向量归约指令：一条指令把一个向量寄存器的前 vl 个元素累加到一个标量上。
static float vredusum(float s, const Vec a) {
  st.insts[C_ARITH]++;
  st.chain++;
  for (int i = 0; i < vl; i++) s = s + a[i];
  return s;
}

float dot(int n, const float *x, const float *y) {
  Vec va, vb, acc;
  vclear(acc);
  int done = 0;
  while (n > 0) {
    int k = vsetvl(n);                   // 这一轮处理 k 个元素，k 由硬件决定
    vld(va, &x[done], k);
    vld(vb, &y[done], k);
    vfmacc(acc, va, vb, k);              // 只有前 k 个分道参与运算，其余分道保持原值
    ctrl(5);     // 剩余个数减去 k、由 k 算出字节步长、两个指针各前进一条、条件跳转
    done += k;
    n -= k;
  }
  vsetvl(vlmax);                         // 归约之前把向量长度设回最大值
  return vredusum(0.0f, acc);
}
