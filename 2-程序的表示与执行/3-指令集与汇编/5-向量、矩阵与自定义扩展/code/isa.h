// 一个只数指令的指令集模型。每条“指令”写成一个 C 函数，调用一次就相当于机器发出一条指令；
// 函数在数指令的同时真的把运算做出来，于是各步算出的点积可以逐个对照。
#ifndef ISA_H
#define ISA_H

#include <math.h>
#include <stdio.h>
#include <string.h>

#define VMAX 64                  // 一个打包寄存器最多装得下的元素个数
#define FMA_LAT 4                // 乘加的结果要 4 个周期之后才能被下一条指令读到

enum { C_MEM, C_ARITH, C_CTRL, C_CFG, NCLASS };   // 访存、运算、控制、配置

typedef struct {
  long insts[NCLASS];            // 四类指令各发出了多少条
  long chain;                    // 累加的依赖链上串起来的运算次数
  long macs;                     // 真正完成的乘加次数
} Stat;

typedef float Vec[VMAX];         // 一个打包寄存器，每个分道是一个 32 位浮点数

extern Stat st;
extern int hwloop;               // 非零时循环控制由硬件的循环指令承担，不再占用指令槽

static inline float flw(const float *p) {          // 装入一个 32 位浮点数
  st.insts[C_MEM]++;
  return *p;
}

static inline float fmul(float a, float b) {       // 浮点乘法
  st.insts[C_ARITH]++;
  st.macs++;
  return a * b;
}

static inline float fadd(float a, float b) {       // 浮点加法，它接在累加的依赖链上
  st.insts[C_ARITH]++;
  st.chain++;
  return a + b;
}

static inline float fmadd(float a, float b, float c) {   // 乘加融合，整个表达式只舍入一次
  st.insts[C_ARITH]++;
  st.chain++;
  st.macs++;
  return fmaf(a, b, c);
}

static inline void ctrl(int n) {                   // n 条地址计算与循环控制指令
  if (!hwloop) st.insts[C_CTRL] += n;
}

// 下面是打包指令，参数 w 是这条指令作用的分道数。
static inline void vclear(Vec d) {                 // 把一个打包寄存器整个清零
  st.insts[C_ARITH]++;
  memset(d, 0, sizeof(Vec));
}

static inline void vld(Vec d, const float *p, int w) {   // 装入 w 个相邻的浮点数
  st.insts[C_MEM]++;
  for (int i = 0; i < w; i++) d[i] = p[i];
}

static inline void vmul(Vec d, const Vec a, const Vec b, int w) {    // 各分道分别相乘
  st.insts[C_ARITH]++;
  st.macs += w;
  for (int i = 0; i < w; i++) d[i] = a[i] * b[i];
}

static inline void vadd(Vec d, const Vec a, const Vec b, int w) {    // 各分道分别相加
  st.insts[C_ARITH]++;
  st.chain++;
  for (int i = 0; i < w; i++) d[i] = a[i] + b[i];
}

static inline void vfmacc(Vec d, const Vec a, const Vec b, int w) {  // 各分道分别乘加
  st.insts[C_ARITH]++;
  st.chain++;
  st.macs += w;
  for (int i = 0; i < w; i++) d[i] = fmaf(a[i], b[i], d[i]);
}

// 水平归约。每一步把高半边的分道搬到低位，再做一次分道加法，共走 log2(w) 步，
// 最后一条指令把 0 号分道的值取到标量寄存器里。
static inline float vredsum(const Vec a, int w) {
  Vec t;
  memcpy(t, a, sizeof t);
  for (int k = w / 2; k >= 1; k /= 2) {
    st.insts[C_ARITH] += 2;      // 一条置换指令，一条分道加法指令
    st.chain++;
    for (int i = 0; i < k; i++) t[i] = t[i] + t[i + k];
  }
  st.insts[C_ARITH]++;           // 把 0 号分道取到标量寄存器
  return t[0];
}

static inline long total_insts(void) {
  long s = 0;
  for (int i = 0; i < NCLASS; i++) s += st.insts[i];
  return s;
}

// 周期估计。机器每个周期发出一条指令，同时累加的依赖链上每一步都要等前一步的结果，
// 所以周期数取发射所需的周期与依赖链所需的周期两者中较大的那一个。
static inline long cycles(void) {
  long issue = total_insts(), dep = st.chain * FMA_LAT;
  return issue > dep ? issue : dep;
}

#endif
