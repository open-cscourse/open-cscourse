/* 本机解析出的 qemu virt 设备树给出的地址与中断号，逐条对得上 virt.dtb：
   serial@10000000 的 compatible 是 ns16550a，reg 窗口 0x100 字节，interrupts 是 10，
   clock-frequency 是 0x384000 即 3686400 赫兹；plic@c000000 的窗口 0x600000 字节，
   riscv,ndev 是 0x5f 即 95，interrupts-extended 的第一个上下文是 0 号 hart 的机器模式；
   virtio_mmio@10001000 到 @10008000 共八个槽位，中断号依次是 1 到 8。 */
#ifndef DEV_H
#define DEV_H
#include "platform.h"

#define UART_BASE   0x10000000UL
#define UART_CLOCK  3686400U
#define UART_IRQ    10

/* 16550 的寄存器编号。THR 与 RHR 共用 0 号，写是发送、读是接收。 */
enum { R_THR = 0, R_RHR = 0, R_IER = 1, R_FCR = 2, R_LCR = 3, R_LSR = 5 };
enum { IER_RX = 0x01, IER_TX = 0x02 };      /* 收到数据、发送保持寄存器空出来 */
enum { LSR_RX_READY = 0x01, LSR_TX_IDLE = 0x20 };

/* 平台级中断控制器。按 SiFive 的 PLIC 规格，优先级表在偏移 0，
   第 c 号上下文的使能位图在 0x2000 + 0x80c，阈值与认领寄存器在 0x200000 + 0x1000c。 */
#define PLIC_BASE   0x0c000000UL
#define PLIC_PRIO(irq)   ((volatile u32 *)(PLIC_BASE + 4 * (irq)))
#define PLIC_ENABLE(ctx) ((volatile u32 *)(PLIC_BASE + 0x2000 + 0x80 * (ctx)))
#define PLIC_THRESH(ctx) ((volatile u32 *)(PLIC_BASE + 0x200000 + 0x1000 * (ctx)))
#define PLIC_CLAIM(ctx)  ((volatile u32 *)(PLIC_BASE + 0x200004 + 0x1000 * (ctx)))
#define PLIC_CTX_M0 0                        /* 0 号 hart 的机器模式上下文 */

#define VIRTIO_SLOT(n) (0x10001000UL + 0x1000UL * (n))   /* 槽位 n 的基地址，n 从 0 数起 */
#define VIRTIO_IRQ(n)  ((n) + 1)                         /* 槽位 n 的中断号 */

#define MIE_MEIE (1UL << 11)                 /* 机器模式外部中断使能 */
#define MSTATUS_MIE (1UL << 3)               /* 全局中断使能 */
#define CAUSE_INTR (1UL << 63)
#define CAUSE_M_EXT 11                       /* 中断栏里的 11 号：机器模式外部中断 */

void uart_init(void);

#endif
