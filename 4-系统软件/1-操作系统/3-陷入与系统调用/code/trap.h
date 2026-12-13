/* 陷入现场，以及读写控制状态寄存器的几个小函数。
   现场的布局必须与 start*.S 里的偏移逐字对上：x[n] 在 8n，ksp 在 256，epc 在 264。 */
#ifndef TRAP_H
#define TRAP_H
#include "platform.h"

struct trapframe {
  u64 x[32];          /* 32 个通用寄存器，x0 那一格空着不用 */
  u64 ksp;            /* 内核栈顶，用户态陷进来时靠它换栈 */
  u64 epc;            /* 被打断的那条指令的地址 */
};

/* 常用寄存器在现场里的下标，按 RISC-V 的寄存器编号。 */
enum { R_SP = 2, R_A0 = 10, R_A1 = 11, R_A2 = 12, R_A7 = 17 };

/* mcause 里会出现的几个编号，取自 RISC-V 特权架构规范的原因表。 */
enum {
  CAUSE_ILLEGAL = 2, CAUSE_BREAKPOINT = 3,
  CAUSE_LOAD_FAULT = 5, CAUSE_STORE_FAULT = 7,
  CAUSE_ECALL_U = 8, CAUSE_ECALL_M = 11,
  CAUSE_TIMER_M = 7,                      /* 中断栏里的 7 号，与异常栏的 7 号各编各的 */
};
#define CAUSE_INTR (1UL << 63)            /* mcause 的最高位，1 表示这次陷入是中断 */

#define CSRR(name) ({ u64 v_; __asm__ volatile ("csrr %0, " #name : "=r"(v_)); v_; })
#define CSRW(name, v) __asm__ volatile ("csrw " #name ", %0" :: "r"((u64)(v)))

#define MSTATUS_MPP  (3UL << 11)          /* mret 回去的特权级：00 用户，11 机器 */
#define MSTATUS_MPIE (1UL << 7)           /* 陷入之前的中断使能位存在这里 */
#define MSTATUS_MIE  (1UL << 3)           /* 全局中断使能的总开关 */

static inline u64 rdcycle(void) { return CSRR(cycle); }

const char *cause_name(u64 cause);        /* 把原因编号译成一句话 */
int inst_len(u64 pc);                     /* 这个地址上的指令占几个字节 */
void pmp_user(u64 lo, u64 hi);            /* 把保护窗口开在 [lo, hi) 上 */
void usertrapret(struct trapframe *tf);   /* 配好 mstatus 再下去，不返回 */
void run_user(struct trapframe *tf, u64 entry, u64 arg);   /* 从头跑一个用户程序 */
__attribute__((noreturn)) void userret(struct trapframe *tf);   /* start2.S 里的那一段 */
extern void (*intr_hook)(struct trapframe *tf);   /* 内核态收到中断时调用它 */

/* 链接脚本划出来的几个地址：用户区间的两端、两个栈顶。 */
extern char _user_start[], _user_end[], _user_stack_top[], _stack_top[];

#endif
