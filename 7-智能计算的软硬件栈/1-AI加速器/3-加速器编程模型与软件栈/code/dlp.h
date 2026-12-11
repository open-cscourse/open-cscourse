// 本小节各步共用的定义。被加速的卷积层、片外主存的布局和代价模型与小节 2 完全相同：
// 这一节一处也不改硬件，只改程序的写法，所以各步的周期数与小节 2 的各步直接可比。
#ifndef DLP_H
#define DLP_H
#include <stdint.h>
#include <stdio.h>

// 卷积层的形状：32 个输入通道的 28×28 特征图，3×3 卷积核，四周补一圈零，32 个输出通道。
enum { CI = 32, HI = 28, WI = 28, KH = 3, KW = 3, PAD = 1, CO = 32, HO = 28, WO = 28 };
enum { HP = HI + 2 * PAD, WP = WI + 2 * PAD };    // 补零之后的输入特征图尺寸
#define MACS ((long)HO * WO * CO * CI * KH * KW)  // 这个层一共要做的乘加次数

// 三个张量都存放在片外主存里，通道放在最内层，一个元素占 4 个字节。
enum { ELEM = 4 };
extern int32_t ifm[HP][WP][CI];
extern int32_t wgt[CO][KH][KW][CI];
extern int32_t ofm[HO][WO][CO];

// 最后一步在卷积之后接整流线性激活与 2×2 最大池化，结果放在这里。
enum { PH = HO / 2, PW = WO / 2 };
extern int32_t pfm[PH][PW][CO];
extern int check_pool;               // 由最后一步置 1，main.c 于是改为比较 pfm

// 代价模型。周期是本节比较各种写法的唯一尺度。
enum {
  MEM_LATENCY = 100,     // 一次片外访存从发出到数据到达的延迟
  MEM_BYTES = 16,        // 片外端口每周期能搬运的字节数
  N = 16,                // 矩阵运算单元的阵列边长
  VEC_LANES = 16,        // 向量运算单元每周期处理的元素个数
  VEC_LATENCY = 6,       // 向量运算单元的流水级数
  KMAX = 4,              // 这台机器上的核数
  LAUNCH = 2000,         // 主机下发一次核函数的开销，按 2 微秒、主频 1 GHz 折算
};

// 三块便笺的容量，与小节 2 第 3 步的 SPAD_I、SPAD_W、SPAD_O 相同。
enum { NRAM_SIZE = 64 * 1024, WRAM_SIZE = 64 * 1024, ORAM_SIZE = 32 * 1024 };

// 指令分成五类，每类分别统计条数与占用的周期数。
enum { C_MEM, C_MAC, C_VEC, C_CTRL, C_DMA, NC };
typedef struct {
  long macs;             // 已完成的乘加次数
  long bytes;            // 与片外主存之间搬运的字节数
  long insts[NC];        // 各类指令的条数
  long cyc[NC];          // 各类指令占用的周期数
  long span;             // 按时间线计时：最后一个部件停下的那一拍
} Stat;
extern Stat st;

long core_busy(int b);               // 第 b 个核的运算单元忙着的周期数
long cycles(void);                   // st.span 为 0 时取各类周期之和，否则取时间线的长度
double roofline(int peak);           // 屋顶线：峰值算力与算术强度乘以带宽，取更小的一个
void common(void);                   // 打印各步共用的统计量
void run(int argc, char **argv);     // 由各步实现：用这一步的写法算完这个卷积层
void report(void);                   // 由各步实现：打印这一步关心的统计量
#endif
