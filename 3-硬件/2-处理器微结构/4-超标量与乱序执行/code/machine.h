// 各阶段模拟器共用的定义。
#include <stdint.h>

// 取出 x 的第 hi 位到第 lo 位（含两端），右对齐。
#define BITS(x, hi, lo) (((x) >> (lo)) & ((1u << ((hi) - (lo) + 1)) - 1))
// 把 n 位的补码数符号扩展成 32 位。
#define SEXT(x, n)      ((int32_t)((uint32_t)(x) << (32 - (n))) >> (32 - (n)))
// 按字节地址访问数据存储器。只支持按 4 字节对齐的整字访问；取模是为了不越界，
// 真实硬件同样只看地址的低若干位。
#define DMEM(a)         dmem[(a) / 4 % 1024]

extern uint32_t pc, x[32];              // 取指用的 PC 与寄存器堆（乱序核里的寄存器堆见各阶段）
extern uint32_t imem[1024], dmem[1024]; // 指令存储器与数据存储器，各 4 KiB
extern uint32_t prog_end;               // 程序的结束地址，取指到这里就停止
extern long retired;                    // 已经完成的指令条数，只用于统计
extern int cycle;                       // 已经执行的周期数

void step(void);                        // 执行一个时钟周期
int halted(void);                       // 程序是否已经执行完，流水线是否已经排空
uint32_t reg(int r);                    // 读出程序员眼中的逻辑寄存器 r
void show_trace(void);                  // 打印逐周期的流水线视图
