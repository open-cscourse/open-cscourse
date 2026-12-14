// 5.3.2 那层形状像 CUDA 的接口，加上一条矩阵乘累加指令和一条片段装载指令。
// 本机没有 GPU，这里只保留编程模型的形状；线程束、访存事务、存储体的计价参数与 5.3.1、
// 5.3.2 的模型机完全相同，照搬不改，两小节的数因此可以直接对照。
#ifndef TC_H
#define TC_H
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

// 与 5.3.1、5.3.2 相同的代价模型：通道数、访存延迟、乘加延迟、事务粒度、元素字节、存储体数
enum { WARP = 32, LAT_MEM = 200, LAT_ALU = 4, SECTOR = 32, ELEM = 4, BANKS = 32 };
// 与 5.3.2 相同的一个流多处理器的资源上限：线程束槽位、调度分组、常驻块数、线程数、共享存储字数
enum { SLOTS = 64, GROUP = 4, MAX_BLK = 16, MAX_THR = 2048, SMEM = 8192 };
enum { BLK_THR = 1024, MAXPH = 48 };   // 一个块最多的线程数与最多经过的屏障数
enum { NN = 128 };                     // 仍然是 128 阶方阵的矩阵乘，与 5.3.2 同一个计算

// 本小节新加的三个参数。矩阵乘累加指令的形状取 16×16×16，与《CUDA C++ Programming Guide》
// v10.2 给出的 WMMA 形状之一一致。张量单元的吞吐按 A100 定价：一个流多处理器 4 个张量核心、
// 每个每周期 256 次 FP16 乘加，合计 1024 次，于是一条 4096 次乘加的指令占住它 4 拍。
// 结果回到累加器片段的延迟取 16 拍，和 5.3.1 的 LAT_ALU 一样是模型的取值，不是实测。
enum { MT = 16, MMA_MAC = MT * MT * MT, MMA_II = 4, LAT_MMA = 16 };

typedef struct { int x, y, z; } dim3;

// 一个线程看得见的四组内置变量，加上模拟器自己用的线程序号
typedef struct { dim3 tid, bid, bdim, gdim; int idx; } Ctx;
extern Ctx *cu;
#define threadIdx (cu->tid)
#define blockIdx  (cu->bid)
#define blockDim  (cu->bdim)
#define gridDim   (cu->gdim)

typedef struct { const uint32_t *a, *b; uint32_t *c; long n; } Arg;
typedef void (*Kernel)(Arg);

// 一个片段：矩阵乘累加指令要求的那部分操作数，摊在一条通道的 8 个寄存器里
typedef struct { uint32_t x[8]; } Frag;

// 设备侧。全局与共享存储的每次访问都经过一次调用，模拟器才数得到这 32 个地址。
uint32_t ld(const uint32_t *p, long i);
void st(uint32_t *p, long i, uint32_t v);
uint32_t sh_ld(long i);
void sh_st(long i, uint32_t v);
uint32_t mad(uint32_t acc, uint32_t a, uint32_t b);
void __syncthreads(void);

// 片段在通道上的布局，按 PTX 为 mma.sync.aligned.m16n8k16 规定的规则写成：
// 令 g = 通道号 / 4、t = 通道号 % 4，A 与累加器的 8 个元素落在第 g、g+8 行，
// 第 2t、2t+1 与 2t+8、2t+9 列；B 的 8 个元素落在第 2t、2t+1 与 2t+8、2t+9 行，第 g、g+8 列。
void frag_pos_a(int l, int s, int *r, int *c);         // A 与累加器 D 共用这一套
void frag_pos_b(int l, int s, int *r, int *c);
// 一条片段装载指令：整个线程束一起把共享存储里一块 16×16 的矩阵按上面的布局读进寄存器。
// 参数是这块矩阵在共享存储里的起始字与行宽，两个版本分别按 A 和 B 的布局分发。
Frag ldm_a(long base, long stride);
Frag ldm_b(long base, long stride);
int lane(void);                        // 本线程在它那个线程束里的通道号
// 一条矩阵乘累加指令：一个线程束协同完成 D = A·B + D，形状 16×16×16，一共 4096 次乘加。
void mma(Frag *d, const Frag *a, const Frag *b);

// 主机侧
void dev_init(void);
void launch(Kernel f, dim3 grid, dim3 block, long smem_words, Arg g);
void device_sync(void);
Arg dev_arg(void);

typedef struct {
  long insts;      // 发射出去的指令条数
  long mma;        // 其中矩阵乘累加指令的条数
  long cycles;     // 周期数
  long idle;       // 没有任何线程束可以发射的周期数
  long trans;      // 片外访存事务数
  long gld;        // 其中取数的事务数
  long bank_cyc;   // 共享存储占住端口的拍数，含存储体冲突
  long macs;       // 做成的乘加次数，各步必须相同
} Stat;
extern Stat hw;
extern char note[256];
void run(int argc, char **argv);

// 第 i 个元素的值，与 5.3.2 同一套，参考实现因此可以逐位比较
static inline uint32_t src(long i) {
  uint32_t v = (uint32_t)i * 2654435761u;
  return (v ^ (v >> 15)) | 1u;
}
static inline uint32_t ma(long i, long k) { return src(i * NN + k); }
static inline uint32_t mb(long k, long j) { return src(40503 + k * NN + j); }

#endif
