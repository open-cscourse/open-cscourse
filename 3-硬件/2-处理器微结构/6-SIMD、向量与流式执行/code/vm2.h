// 在向量机器上加入周期模型：多车道，以及可选的链接执行。
#include "vm1.h"

enum { MEM, MUL, ADD, NUNIT };       // 三个功能单元：访存、乘法、加法

static int lanes = 2;                // 车道数，每个周期每个功能单元处理 lanes 个元素
static int chaining = 1;             // 非零表示允许链接
static int unit_free[NUNIT];         // 各功能单元下一次空闲的周期
static int first[NVREG], whole[NVREG];   // 寄存器的第一组元素、全部元素就绪的周期
static int prev_start, finish;       // 上一条指令的开始周期，以及全部指令完成的周期

// 发射一条指令：它在 unit 上执行，流水线延迟为 lat，写 vd，读 vs1 和 vs2（-1 表示没有）。
static inline void issue(int unit, int lat, int vd, int vs1, int vs2) {
  int groups = (vl + lanes - 1) / lanes;           // 元素分成的组数，每组占一个周期
  int s = unit_free[unit] > prev_start ? unit_free[unit] : prev_start;
  int src[2] = {vs1, vs2};
  for (int k = 0; k < 2; k++) {
    if (src[k] < 0) continue;
    int ready = chaining ? first[src[k]] : whole[src[k]];
    if (ready > s) s = ready;
  }
  unit_free[unit] = s + groups;
  prev_start = s;
  if (vd >= 0) { first[vd] = s + lat; whole[vd] = s + lat + groups; }
  if (s + lat + groups > finish) finish = s + lat + groups;
}

static inline void tvle(int vd, const float *p) { vle(vd, p); issue(MEM, 4, vd, -1, -1); }
static inline void tvse(int vs, float *p) { vse(vs, p); issue(MEM, 1, -1, vs, -1); }
static inline void tvfmul_vf(int vd, int vs, float f) { vfmul_vf(vd, vs, f); issue(MUL, 3, vd, vs, -1); }
static inline void tvfadd_vv(int vd, int a, int b) { vfadd_vv(vd, a, b); issue(ADD, 3, vd, a, b); }
