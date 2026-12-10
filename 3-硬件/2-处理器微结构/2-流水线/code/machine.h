// 各阶段模拟器共用的定义。
#include <stdint.h>

// 取出 x 的第 hi 位到第 lo 位（含两端），右对齐。
#define BITS(x, hi, lo) (((x) >> (lo)) & ((1u << ((hi) - (lo) + 1)) - 1))
// 把 n 位的补码数符号扩展成 32 位。
#define SEXT(x, n)      ((int32_t)((uint32_t)(x) << (32 - (n))) >> (32 - (n)))
// 按字节地址访问数据存储器。只支持按 4 字节对齐的整字访问；取模是为了不越界，
// 真实硬件同样只看地址的低若干位。
#define DMEM(a)         dmem[(a) / 4 % 1024]

extern uint32_t pc, x[32];              // 状态元件 PC 与 32 个寄存器
extern uint32_t imem[1024], dmem[1024]; // 状态元件指令存储器与数据存储器，各 4 KiB
extern long retired;                    // 已经完成写回的指令条数，只用于统计

void step(void);                        // 执行一个时钟周期
