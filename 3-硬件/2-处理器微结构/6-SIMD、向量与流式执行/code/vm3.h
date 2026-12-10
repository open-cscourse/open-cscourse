// 在向量机器上加入掩码和索引访存。
#include "vm1.h"

static int vi[NVREG][VLMAX];         // 整数向量寄存器，装索引
static unsigned char vmask[VLMAX];   // 掩码寄存器，每个元素一个字节，非零表示参与运算

static inline void vle_i(int vd, const int *p) {            // 装入整数向量
  for (int i = 0; i < vl; i++) vi[vd][i] = p[i];
}
static inline void vmfgt_vf(int vs, float f) {              // vmask[i] = (vs[i] > f)
  for (int i = 0; i < vl; i++) vmask[i] = v[vs][i] > f;
}
static inline void vfmacc_vf_m(int vd, float f, int vs) {   // 带掩码：只更新掩码为 1 的元素
  for (int i = 0; i < vl; i++)
    if (vmask[i]) v[vd][i] += f * v[vs][i];
}
static inline void vluxei(int vd, const float *base, int vidx) {   // 收集：vd[i] = base[索引[i]]
  for (int i = 0; i < vl; i++) v[vd][i] = base[vi[vidx][i]];
}
static inline void vsuxei(int vs, float *base, int vidx) {         // 分散：base[索引[i]] = vs[i]
  for (int i = 0; i < vl; i++) base[vi[vidx][i]] = v[vs][i];
}
