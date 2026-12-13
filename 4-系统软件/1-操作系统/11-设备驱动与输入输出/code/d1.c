/* 第 1 步：让设备来找我。给串口开发送中断，处理函数从环形缓冲区里取下一个字节，
   主程序同时做自己的事。量出每次中断的固定开销，以及处理器真正空出来多少。 */
#include "dev.h"

static volatile u8 *uart = (volatile u8 *)UART_BASE;

static char ring[256];                /* 处理函数与主程序之间的共享缓冲区 */
static volatile u32 head, tail;       /* 主程序往 head 填，处理函数从 tail 取 */
static volatile u64 irqs, in_handler; /* 中断次数，以及待在处理函数里的总拍数 */
static volatile u64 work;             /* 主程序在等发送完成的这段时间里干了多少活 */

/* 把串口的中断接到处理器上：设备这一侧开发送中断，平台级中断控制器这一侧
   给 10 号中断一个非零优先级并在 0 号 hart 的机器模式上下文里放行。 */
static void uart_intr_on(void) {
  *PLIC_PRIO(UART_IRQ) = 1;
  *PLIC_THRESH(PLIC_CTX_M0) = 0;
  *PLIC_ENABLE(PLIC_CTX_M0) |= 1u << UART_IRQ;
  uart[R_IER] = IER_TX;
  CSRS(mie, MIE_MEIE);
  CSRS(mstatus, MSTATUS_MIE);
}

static void uart_intr_off(void) {
  uart[R_IER] = 0;
  __asm__ volatile ("csrc mstatus, %0" :: "r"(MSTATUS_MIE));
}

/* 中断侧：取走一个字节送进设备。缓冲区空了就关掉发送中断，
   否则发送保持寄存器一直是空的，设备会立刻再来一次。 */
void trap_handler(void) {
  u64 t0 = CSRR(cycle);
  u64 cause = CSRR(mcause);
  if (cause != (CAUSE_INTR | CAUSE_M_EXT)) { print("意外的陷入 %lu\n", cause); halt(1); }
  u32 irq = *PLIC_CLAIM(PLIC_CTX_M0);           /* 认领：问清是哪个设备 */
  if (irq == UART_IRQ) {
    irqs++;
    if (tail != head) uart[R_THR] = (u8)ring[tail++ % sizeof ring];
    else uart[R_IER] = 0;
  }
  *PLIC_CLAIM(PLIC_CTX_M0) = irq;               /* 完成：告诉控制器这一个处理好了 */
  in_handler += CSRR(cycle) - t0;
}

static const char msg[] = "polling the line status register for every single byte\r\n";

int kmain(void) {
  uart_init();
  u64 n = 0;
  while (msg[n]) n++;
  for (u64 i = 0; i < n; i++) ring[head++ % sizeof ring] = msg[i];

  u64 c0 = CSRR(cycle);
  uart_intr_on();
  while (tail != head) work++;                  /* 发送期间处理器做自己的事 */
  u64 c1 = CSRR(cycle);
  uart_intr_off();

  print("字节 %lu，中断 %lu 次，总共 %lu 拍，其中处理函数占 %lu 拍\n",
        n, irqs, c1 - c0, in_handler);
  print("每次中断 %lu 拍，每字节 %lu 拍，主程序在这期间转了 %lu 圈\n",
        in_handler / irqs, (c1 - c0) / n, work);
  halt(0);
  return 0;
}
