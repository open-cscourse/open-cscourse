// 一台 SIMT 模型机的公共部分：机器参数、被加速的计算、统计量与参考实现。
// 这台机器不是任何一款真实 GPU，它只是把线程束、发射槽、访存事务、存储体这几件事
// 做成可以数的量；真机的数字另有出处，见正文。
#ifndef SIMT_H
#define SIMT_H
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

enum { WARP = 32, VEC = 8 };          // 线程束的通道数；本机 AVX2 一次能装的单精度数
enum { N = 1 << 16, NWARP = N / WARP };  // 元素个数与线程束个数
enum { TERMS = 16, THEN_MAD = TERMS - 1, ELSE_MAD = 5, TAIL_MAD = 2 };

// 代价模型：访存延迟、算术延迟、访存事务的粒度与便笺的存储体数
enum { LAT_MEM = 200, LAT_ALU = 4, SECTOR = 32, ELEM = 4, BANKS = 32 };
enum { TILE = 32 };                   // 便笺里一块数据的行数与列数

typedef struct {
  long insts;      // 发射出去的指令条数，一条指令一个发射槽
  long lane_ops;   // 活跃通道上真正算出来的结果个数
  long cycles;     // 周期数
  long idle;       // 没有任何线程束可以发射的周期数
  long trans;      // 片外访存事务数
  long bank_cyc;   // 便笺被存储体冲突拖掉的拍数
} Stat;

extern Stat st;
extern uint32_t y[N];                  // 模型机算出来的结果
extern char note[256];                 // 各步自己要补报的量
void run(int argc, char **argv);       // 每一步各实现一个
uint32_t refval(long i);               // 每一步各给一个直接用 C 写的参考实现

// 第 i 个输入元素。乘一个大奇数再异或高位，保证相邻元素的值毫无关系。
static inline uint32_t src(long i) {
  uint32_t v = (uint32_t)i * 2654435761u;
  return (v ^ (v >> 15)) | 1u;
}

// 秦九韶法求一个 m 次多项式的值，一次迭代是一条乘加指令，共 m 条。
static inline uint32_t poly(uint32_t x, int m) {
  uint32_t v = (uint32_t)(2 * m + 1);
  for (int k = m - 1; k >= 0; k--) v = v * x + (uint32_t)(2 * k + 1);
  return v;
}

#endif
