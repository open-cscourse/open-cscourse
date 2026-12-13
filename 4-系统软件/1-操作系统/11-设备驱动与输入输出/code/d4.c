/* 第 6 步：中断风暴与两段式处理。同一串字符用三种办法送出去：一字节一次中断、
   一次中断灌满设备的 16 字节队列、以及干脆关掉中断回到轮询。 */
#include "dev.h"

static volatile u8 *uart = (volatile u8 *)UART_BASE;

static char ring[1024];
static volatile u32 head, tail;
static volatile u64 irqs, in_handler, max_handler, work;
static u32 batch = 1;                 /* 一次中断最多送几个字节 */

static void intr_on(void) {
  *PLIC_PRIO(UART_IRQ) = 1;
  *PLIC_THRESH(PLIC_CTX_M0) = 0;
  *PLIC_ENABLE(PLIC_CTX_M0) |= 1u << UART_IRQ;
  uart[R_IER] = IER_TX;
  CSRS(mie, MIE_MEIE);
  CSRS(mstatus, MSTATUS_MIE);
}
static void intr_off(void) {
  uart[R_IER] = 0;
  __asm__ volatile ("csrc mstatus, %0" :: "r"(MSTATUS_MIE));
}

void trap_handler(void) {
  u64 t0 = CSRR(cycle);
  u32 irq = *PLIC_CLAIM(PLIC_CTX_M0);
  if (irq == UART_IRQ) {
    irqs++;
    u32 k = 0;
    while (k < batch && tail != head) { uart[R_THR] = (u8)ring[tail++ % sizeof ring]; k++; }
    if (tail == head) uart[R_IER] = 0;
  }
  *PLIC_CLAIM(PLIC_CTX_M0) = irq;
  u64 d = CSRR(cycle) - t0;
  in_handler += d;
  if (d > max_handler) max_handler = d;
}

static const char msg[] = "an interrupt for every byte is the cheapest way to lose a processor\r\n";
static u64 len;

static void fill(void) {
  head = tail = 0;
  for (u64 i = 0; i < len; i++) ring[head++ % sizeof ring] = msg[i];
}

/* 中断式送完整串，返回占用的拍数。batch 决定每次中断送几个字节。 */
static u64 by_intr(u32 b) {
  batch = b;
  irqs = in_handler = max_handler = work = 0;
  fill();
  u64 c0 = CSRR(cycle);
  intr_on();
  while (tail != head) work++;
  u64 c1 = CSRR(cycle);
  intr_off();
  return c1 - c0;
}

int kmain(void) {
  uart_init();
  while (msg[len]) len++;

  u64 a = by_intr(1);
  u64 ai = irqs, ah = in_handler, am = max_handler, aw = work;
  u64 b = by_intr(16);
  u64 bi = irqs, bh = in_handler, bm = max_handler, bw = work;

  /* 轮询：关掉中断，自己读状态寄存器。 */
  u64 reads = 0;
  u64 c0 = CSRR(cycle);
  for (u64 i = 0; i < len; i++) {
    while (reads++, !(uart[R_LSR] & LSR_TX_IDLE));
    uart[R_THR] = (u8)msg[i];
  }
  u64 c1 = CSRR(cycle);

  print("一字节一中断：%lu 字节 %lu 次中断，共 %lu 拍，处理函数 %lu 拍，最长一次 %lu 拍，主程序 %lu 圈\n",
        len, ai, a, ah, am, aw);
  print("一次灌 16 字节：%lu 字节 %lu 次中断，共 %lu 拍，处理函数 %lu 拍，最长一次 %lu 拍，主程序 %lu 圈\n",
        len, bi, b, bh, bm, bw);
  print("轮询：%lu 字节读状态 %lu 次，共 %lu 拍\n", len, reads, c1 - c0);
  print("一次中断共 %lu 拍，其中处理函数本体 %lu 拍，进出陷入 %lu 拍\n",
        a / ai, ah / ai, a / ai - ah / ai);
  print("每字节：一字节一中断 %lu 拍，一次灌 16 字节 %lu 拍，轮询 %lu 拍\n",
        a / len, b / len, (c1 - c0) / len);
  halt(0);
  return 0;
}
