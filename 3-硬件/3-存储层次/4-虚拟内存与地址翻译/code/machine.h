// 各阶段模拟器共用的定义。
#include <stdint.h>

// 取出 x 的第 hi 位到第 lo 位（含两端），右对齐。
#define BITS(x, hi, lo) (((x) >> (lo)) & ((1u << ((hi) - (lo) + 1)) - 1))
// 把 n 位的补码数符号扩展成 32 位。
#define SEXT(x, n)      ((int32_t)((uint32_t)(x) << (32 - (n))) >> (32 - (n)))

// 物理内存统一存放指令和数据，共 16 MiB，按字节编址，只支持按 4 字节对齐的整字访问。
#define MEM_SIZE (16u << 20)

extern uint32_t pc, x[32];              // 状态元件 PC 与 32 个寄存器
extern uint32_t mem[MEM_SIZE / 4];      // 物理内存
extern uint32_t mepc, mcause, mtvec, mtval;   // 控制状态寄存器，由各阶段的模拟器定义
extern uint32_t tlb_hits, tlb_misses, walk_reads;   // 统计量：TLB 命中与缺失次数，读页表项的次数

void step(void);                        // 执行一个时钟周期
