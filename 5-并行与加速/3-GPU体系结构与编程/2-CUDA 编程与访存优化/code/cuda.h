// 一层最小的、形状像 CUDA 的接口，跑在一台周期级的 SIMT 模型机上。
// 本机没有 GPU，CUDA 编不了也跑不了，所以这里只保留编程模型的形状：核函数、网格与线程块
// 的三级编号、块内共享存储、块内屏障、主机侧的启动与同步。硬件侧的代价模型与 5.3.1 的
// 模型机取同一组参数，两小节的数因此可以互相对照，这里不再重新标定。
#ifndef CUDA_H
#define CUDA_H
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

// 代价模型：线程束通道数、访存延迟、乘加延迟、事务粒度、元素字节数、共享存储的存储体数
enum { WARP = 32, LAT_MEM = 200, LAT_ALU = 4, SECTOR = 32, ELEM = 4, BANKS = 32 };
// 一个流多处理器的资源上限：线程束槽位、两级调度的分组、常驻线程块数、线程数、共享存储字数
enum { SLOTS = 64, GROUP = 4, MAX_BLK = 16, MAX_THR = 2048, SMEM = 8192 };
enum { BLK_THR = 1024, MAXPH = 32 };   // 一个块最多的线程数与最多经过的屏障数
enum { NN = 128 };                     // 被加速的计算是 128 阶方阵的矩阵乘

typedef struct { int x, y, z; } dim3;

// 一个线程看得见的四组内置变量，加上模拟器自己用的线程序号
typedef struct { dim3 tid, bid, bdim, gdim; int idx; } Ctx;
extern Ctx *cu;                        // 当前正在执行的那个线程
#define threadIdx (cu->tid)
#define blockIdx  (cu->bid)
#define blockDim  (cu->bdim)
#define gridDim   (cu->gdim)

// 核函数的参数按值传进去，与 CUDA 一样
typedef struct { const uint32_t *a, *b; uint32_t *c; long n; } Arg;
typedef void (*Kernel)(Arg);

// 设备侧：全局存储与共享存储的访问都要经过一次调用，模拟器才数得到这 32 个地址；
// 真实 CUDA 里它们就是普通的下标表达式和 __shared__ 数组。
uint32_t ld(const uint32_t *p, long i);
void st(uint32_t *p, long i, uint32_t v);
uint32_t sh_ld(long i);
void sh_st(long i, uint32_t v);
uint32_t mad(uint32_t acc, uint32_t a, uint32_t b);
void __syncthreads(void);

// 主机侧：准备数据、启动核函数、等设备做完
void dev_init(int a_colmajor);
void launch(Kernel f, dim3 grid, dim3 block, long smem_words, Arg g);
void device_sync(void);
Arg dev_arg(void);

typedef struct {
  long insts;      // 发射出去的指令条数
  long lane_ops;   // 活跃通道上真正算出来的结果个数
  long cycles;     // 周期数
  long idle;       // 没有任何线程束可以发射的周期数
  long trans;      // 片外访存事务数
  long gld;        // 其中取数的事务数
  long bank_cyc;   // 共享存储占住端口的拍数，含存储体冲突
  long macs;       // 活跃通道上做成的乘加次数，各步必须相同
} Stat;
extern Stat hw;
extern char note[256];
void run(int argc, char **argv);       // 每一步各实现一个

// 第 i 个元素的值。乘一个大奇数再异或高位，保证相邻元素的值毫无关系。
static inline uint32_t src(long i) {
  uint32_t v = (uint32_t)i * 2654435761u;
  return (v ^ (v >> 15)) | 1u;
}
static inline uint32_t ma(long i, long k) { return src(i * NN + k); }
static inline uint32_t mb(long k, long j) { return src(40503 + k * NN + j); }

#endif
