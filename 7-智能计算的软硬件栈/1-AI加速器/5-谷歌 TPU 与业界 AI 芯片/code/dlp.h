// 本小节各步模拟器共用的定义。它与小节 2 的 dlp.h 几乎相同，只多了一个可以改动的片外带宽：
// 本小节要把那台 16×16 的机器一步步改成 TPU v1，带宽是其中一个被改动的参数。
#ifndef DLP_H
#define DLP_H
#include <stdint.h>
#include <stdio.h>

// 卷积层的形状：32 个输入通道的 28×28 特征图，3×3 卷积核，四周补一圈零，32 个输出通道。
enum { CI = 32, HI = 28, WI = 28, KH = 3, KW = 3, PAD = 1, CO = 32, HO = 28, WO = 28 };
enum { HP = HI + 2 * PAD, WP = WI + 2 * PAD };    // 补零之后的输入特征图尺寸
#define MACS ((long)HO * WO * CO * CI * KH * KW)  // 这个层一共要做的乘加次数

// 三个张量都存放在片外存储里，通道放在最内层，一个元素占 4 个字节。
enum { ELEM = 4 };
extern int32_t ifm[HP][WP][CI];
extern int32_t wgt[CO][KH][KW][CI];
extern int32_t ofm[HO][WO][CO];

// 代价模型。周期是本节比较各种设计的唯一尺度。
enum {
  MEM_LATENCY = 100,     // 一次片外访存从发出到数据到达的延迟
  MEM_BYTES = 16,        // 片外存储每个周期能搬运的字节数，前几小节一直用这个值
};
extern int bw;           // 这一步实际使用的片外带宽，由各步自己设定，默认为 MEM_BYTES

// 指令分成四类，每类分别统计条数与占用的周期数。
enum { C_MEM, C_MAC, C_CTRL, C_DMA, NC };
typedef struct {
  long macs;             // 已完成的乘加次数
  long bytes;            // 与片外存储之间搬运的字节数
  long insts[NC];        // 各类指令的条数
  long cyc[NC];          // 各类指令占用的周期数
  long span;             // 按时间线计时的那几步在这里记下最后一个部件停下的那一拍
} Stat;
extern Stat st;

long cycles(void);                   // st.span 为 0 时取各类周期之和，否则取时间线的长度
double roofline(long peak);          // 屋顶线：峰值算力与算术强度乘以带宽，取更小的一个
void common(void);                   // 打印各步共用的统计量
void run(int argc, char **argv);     // 由各步实现：在这台机器上算完这个卷积层
void report(void);                   // 由各步实现：打印这一步关心的统计量
#endif
