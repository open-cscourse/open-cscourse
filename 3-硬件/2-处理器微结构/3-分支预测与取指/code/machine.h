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
extern long ncontrol, nmiss;            // 执行过的控制转移指令条数，以及其中前端预测错误的条数

// 条件分支是否成立。funct3 为 0、1、4、5 时分别对应 beq、bne、blt、bge，比较的是有符号数；
// 本小节的模拟器不支持其余的分支指令，把它们当作不跳转。
static inline int branch_cond(uint32_t f3, uint32_t a, uint32_t b) {
  int lt = (int32_t)a < (int32_t)b;
  return f3 == 0 ? a == b : f3 == 1 ? a != b : f3 == 4 ? lt : f3 == 5 ? !lt : 0;
}

void step(void);                        // 执行一个时钟周期
