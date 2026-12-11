// 设备侧的语言：地址空间限定符、内建变量和内建函数。它们是这台机器的指令集在 C 里的样子，
// 一条内建函数对应硬件的一个动作，实现在 machine.c 里。写法参照寒武纪 BANG C。
#ifndef KERNEL_H
#define KERNEL_H
#include "dlp.h"

// 地址空间限定符，说明一个数组放在哪一块便笺上。真实的编译器据此分配地址并检查容量，
// 这里只把它展开成文件作用域的定义，容量由程序自己用 _Static_assert 检查。
#define __nram__ static          // 输入便笺，每个核私有
#define __wram__ static          // 权重便笺，每个核私有
#define __oram__ static          // 输出便笺，每个核私有

// 内建变量。核函数的每个实例都读到自己的那一份，用它们取出自己该做的那部分工作。
extern int taskId;               // 本次启动中这个任务的编号，取值 0 到 taskDim−1
extern int taskDim;              // 本次启动的任务规模
extern int coreId;               // 执行这个任务的物理核编号
extern int coreDim;              // 本次启动占用的物理核数

// 搬运的方向。真实的语言用同一个方向枚举区分十几种搬运，这里只用到四种。
typedef enum { GDRAM2NRAM, GDRAM2WRAM, GDRAM2ORAM, ORAM2GDRAM } Dir;

// 搬运指令：在片外主存与便笺之间搬 bytes 个字节。同步的那个要等数据到位才返回，
// 异步的那个发出请求就返回，数据什么时候到位要由 __sync_io 确认。
void __memcpy(void *dst, const void *src, long bytes, Dir dir);
void __memcpy_async(void *dst, const void *src, long bytes, Dir dir);

// 带跨步的搬运：一共 segs 段，每段 bytes 个字节，段与段之间源和目的各按自己的跨步前进。
// 张量的一块在片外几乎从不连续，所以搬运指令必须带跨步。
void __memcpy_2d(void *dst, long dst_stride, const void *src, long src_stride,
                 long bytes, long segs, Dir dir);
void __memcpy_2d_async(void *dst, long dst_stride, const void *src, long src_stride,
                       long bytes, long segs, Dir dir);
void __sync_io(void);            // 等这个核发出的全部搬运完成

// 装载权重：把权重便笺上一块 16 行 cols 列的权重移入阵列，元素 (r, c) 取自 base[c * stride + r]。
// 阵列有两组权重寄存器，一组在算的时候另一组可以在装。异步的那个把权重移入闲着的那一组就
// 返回，要等 __wswitch 才切换过去，于是移入的 16 拍可以落在上一条矩阵指令的计算里；
// 同步的那个把移入和切换一起做完，阵列要干等这 16 拍。
void __wload(const int32_t *base, int stride, int cols);
void __wload_async(const int32_t *base, int stride, int cols);
void __wswitch(void);

// 矩阵乘加指令：把输入便笺上 rows×cols 个 16 维向量逐拍推进阵列，与装好的权重相乘，
// 结果流进输出便笺上连续的 rows×cols 个位置，每个位置 tco 个输出通道。
// 第 (r, c) 个向量的首元素在 src + r * row_stride + c * vec_stride；acc 为 0 时覆盖，为 1 时累加。
void __mma(int32_t *dst, const int32_t *src, int rows, int cols,
           int row_stride, int vec_stride, int tco, int acc);

// 向量指令：16 条通道同时处理 16 个元素。整流线性激活按元素做，最大池化在 [h][w][c] 的
// 块上取 2×2 窗口的最大值，输出 [h/2][w/2][c]。
void __relu(int32_t *dst, const int32_t *src, long n);
void __maxpool(int32_t *dst, const int32_t *src, int h, int w, int c);
#endif
