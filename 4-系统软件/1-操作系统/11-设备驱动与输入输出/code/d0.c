/* 第 0 步：设备就是几个寄存器。往串口送一串字符，每送一个字节之前先读状态寄存器，
   数清楚读了多少次、占了多少拍，这就是忙等的全部代价。 */
#include "dev.h"

static volatile u8 *uart = (volatile u8 *)UART_BASE;

static u64 lsr_reads;                 /* 数清楚状态寄存器一共被读了多少次 */

/* 轮询式发送一个字节：等发送保持寄存器空出来，再把字节写进去。
   两个地址上的访问都必须算作真的访问，所以 uart 声明成 volatile。 */
static void tx_poll(char ch) {
  while (lsr_reads++, !(uart[R_LSR] & LSR_TX_IDLE));
  uart[R_THR] = (u8)ch;
}

static const char msg[] = "polling the line status register for every single byte\r\n";

int kmain(void) {
  uart_init();
  u64 n = 0;
  while (msg[n]) n++;

  u64 c0 = CSRR(cycle);
  for (u64 i = 0; i < n; i++) tx_poll(msg[i]);
  u64 c1 = CSRR(cycle);

  print("字节 %lu，状态寄存器读 %lu 次，占 %lu 拍，每字节 %lu 拍\n",
        n, lsr_reads, c1 - c0, (c1 - c0) / n);
  print("发完之后 LSR = 0x%lx，第 5 位是 %lu\n",
        (u64)uart[R_LSR], (u64)((uart[R_LSR] >> 5) & 1));

  /* qemu 把串口线建模成瞬时完成，所以上面的循环一次也没有真的等。
     真机上一个字节要在线上走 10 个位时间，按设备树给出的分频算出来是多少拍。 */
  u64 div = UART_CLOCK / (16 * 115200);
  u64 ns_per_byte = 10 * 1000000000UL / 115200;
  print("分频 %lu，波特率 115200，一个字节 10 个位时间共 %lu 纳秒\n", div, ns_per_byte);
  print("若处理器跑在 1 GHz，等一个字节要空转 %lu 拍\n", ns_per_byte);
  halt(0);
  return 0;
}

void trap_handler(void) { print("第 0 步不该有陷入\n"); halt(1); }
