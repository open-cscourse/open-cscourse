// 本小节各阶段模拟器共用的定义。
#include <stdint.h>

// 取出 x 的第 hi 位到第 lo 位（含两端），右对齐。
#define BITS(x, hi, lo) (((x) >> (lo)) & ((1u << ((hi) - (lo) + 1)) - 1))
// 把 n 位的补码数符号扩展成 32 位。
#define SEXT(x, n)      ((int32_t)((uint32_t)(x) << (32 - (n))) >> (32 - (n)))
// 按字节地址访问数据存储器，只支持按 4 字节对齐的整字访问。
#define DMEM(a)         dmem[(a) / 4 % 1024]

#define NT   2                      // 硬件线程的个数，或者核的个数
#define HALT 0x0000006fu            // jal x0, 0，程序用这条跳到自己的指令表示结束
#define BASE_B 2048                 // 第二个线程（或第二个核）的程序放在这个地址

extern uint32_t pc[NT], x[NT][32];  // 每个线程（核）各有一个 PC 和一套 32 个寄存器
extern uint32_t imem[1024], dmem[1024]; // 指令存储器和数据存储器是共享的，各 4 KiB
extern long cycle;                  // 已经过去的周期数
extern long retired;                // 已经完成写回的指令条数（HALT 和全 0 的空字不计）
extern long done;                   // 最后一次有指令完成写回或有数据返回时的周期编号
extern int nthreads;                // 有程序的线程（核）的个数
extern int lat;                     // 每次访存多花的周期数，用来模拟缓存缺失
extern long delay_b;                // 第二个核比第一个核晚多少个周期开始运行

void step(void);                    // 执行一个时钟周期
