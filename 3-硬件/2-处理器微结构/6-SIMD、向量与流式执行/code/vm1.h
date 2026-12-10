// 一台简化的向量机器：向量寄存器、向量长度寄存器，以及少数几条向量指令。
#include <stdio.h>

#define VLMAX 8                      // 一个向量寄存器最多装 8 个元素
#define NVREG 8                      // 向量寄存器 v0 到 v7

static float v[NVREG][VLMAX];        // 向量寄存器堆
static int vl;                       // 向量长度寄存器：当前指令处理前 vl 个元素
static int vl_log[64], nlog;         // 记录每次 vsetvl 的结果，仅用于观察

// 请求处理 avl 个元素，硬件给出本轮实际处理的个数 min(avl, VLMAX)。
static inline int vsetvl(int avl) {
  vl = avl < VLMAX ? avl : VLMAX;
  vl_log[nlog++] = vl;
  return vl;
}

static inline void vle(int vd, const float *p) {            // 向量装入
  for (int i = 0; i < vl; i++) v[vd][i] = p[i];
}
static inline void vse(int vs, float *p) {                  // 向量存储
  for (int i = 0; i < vl; i++) p[i] = v[vs][i];
}
static inline void vfmul_vf(int vd, int vs, float f) {      // vd = vs * f
  for (int i = 0; i < vl; i++) v[vd][i] = v[vs][i] * f;
}
static inline void vfadd_vv(int vd, int vs1, int vs2) {     // vd = vs1 + vs2
  for (int i = 0; i < vl; i++) v[vd][i] = v[vs1][i] + v[vs2][i];
}
static inline void vfmacc_vf(int vd, float f, int vs) {     // vd = vd + f * vs
  for (int i = 0; i < vl; i++) v[vd][i] += f * v[vs][i];
}
