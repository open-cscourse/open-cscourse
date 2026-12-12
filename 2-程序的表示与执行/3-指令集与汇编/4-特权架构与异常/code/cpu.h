// 本小节各步模拟器共用的定义。模拟的是 RV32I 的一个子集，再加上特权架构的一部分。
#include <stdint.h>
#include <stdio.h>

// 取出 x 的第 hi 位到第 lo 位（含两端），右对齐。
#define BITS(x, hi, lo) (((x) >> (lo)) & ((1u << ((hi) - (lo) + 1)) - 1))
// 把 n 位的补码数符号扩展成 32 位。
#define SEXT(x, n)      ((int32_t)((uint32_t)(x) << (32 - (n))) >> (32 - (n)))
#define MEMWORDS        1024            // 存储器只有 4 KiB，指令和数据放在一起
// 按字节地址访问整字。取模是为了不越界，真实硬件同样只看地址的低若干位。
#define MEM(a)          mem[(a) / 4 % MEMWORDS]

extern uint32_t pc, x[32];              // 程序计数器与 32 个通用寄存器
extern uint32_t mem[MEMWORDS];          // 指令与数据存储器
extern int stop;                        // 非零时机器停下来，不再取指
extern const char *why;                 // 停机的原因，由 main.c 打印出来
extern const char *mode;                // 命令行上给出的运行方式，没有给出时是空串

void step(void);                        // 执行一条指令
void dump(void);                        // 打印这一步新增的状态，由各步自己定义
