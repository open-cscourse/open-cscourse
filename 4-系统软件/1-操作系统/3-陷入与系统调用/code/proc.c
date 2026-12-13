/* 第 2 步起共用的三件事：把保护窗口开在用户区间上、装好现场回到用户态、从头跑一个用户程序。 */
#include "trap.h"

/* 物理内存保护（physical memory protection，PMP）的一个窗口。TOR 模式下第 1 项管的是
   [pmpaddr0, pmpaddr1)，地址字段是字节地址右移两位；第 0 项只提供下界，自己不开权限。
   两项之外的地址不被任何一项命中，用户态一概访问不得，而机器态不受这些项的约束。 */
void pmp_user(u64 lo, u64 hi) {
  CSRW(pmpaddr0, lo >> 2);
  CSRW(pmpaddr1, hi >> 2);
  CSRW(pmpcfg0, 0x0FUL << 8);          /* 第 1 项：TOR 加上可读、可写、可执行 */
}

/* 回到用户态。mret 把特权级设成 mstatus 的 MPP 字段指出的那一级，所以降级靠的是把它清零。 */
void usertrapret(struct trapframe *tf) {
  u64 st = CSRR(mstatus);
  st &= ~MSTATUS_MPP;                  /* MPP 取 00，mret 之后就是用户模式 */
  st |= MSTATUS_MPIE;                  /* 回去之后重新开中断 */
  CSRW(mstatus, st);
  userret(tf);                         /* 汇编里恢复 31 个寄存器，然后 mret */
}

/* 从头跑一个用户程序：现场清干净，栈指针指向用户栈，入口放进 epc，参数放进 a0。 */
void run_user(struct trapframe *tf, u64 entry, u64 arg) {
  for (int i = 0; i < 32; i++) tf->x[i] = 0;
  tf->x[R_SP] = (u64)_user_stack_top;  /* 用户栈，与内核栈不是同一块内存 */
  tf->x[R_A0] = arg;
  tf->ksp = (u64)_stack_top;           /* 下一次陷入时内核要用的栈 */
  tf->epc = entry;
  usertrapret(tf);
}

/* 各步可以在这里挂上自己的中断处理程序，没挂的步里它是空的。 */
void (*intr_hook)(struct trapframe *tf);

/* 内核自己出事时走到这里。中断照常处理，内核接着跑；故障则没有第二道防线。 */
struct trapframe *kerneltrap(struct trapframe *tf) {
  u64 cause = CSRR(mcause);
  if ((cause & CAUSE_INTR) && intr_hook) {
    intr_hook(tf);                     /* 内核态被中断打断，现场在内核栈上，回去接着跑 */
    return tf;
  }
  print("内核自己出事了：陷入 %lu（%s）出事指令 %p 出错地址 %p\n",
        cause, cause_name(cause), tf->epc, CSRR(mtval));
  print("用户程序出事可以把它杀掉，内核出事没有第二道防线，只能停机。\n");
  halt(2);
  return tf;
}
