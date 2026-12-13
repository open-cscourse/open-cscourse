/* 控制台与停机，就是上一小节那三样平台相关的例程。地址不再从设备树问一遍，
   直接用上一小节问出来的结果：qemu virt 机器的 16550 串口在 0x10000000，
   复位设备在 0x100000。内核跑在机器模式，这两个设备由它自己读写。 */
#include "platform.h"

static volatile unsigned char *uart = (volatile unsigned char *)UART_BASE;
static volatile u32 *test = (volatile u32 *)0x00100000UL;

enum { THR = 0, LSR = 5 };            /* 16550 的寄存器编号 */

extern char _end[];
struct heap heap = { 0, 0 };

void putch(char ch) {
  while (!(uart[LSR] & 0x20));        /* 等发送保持寄存器空出来 */
  uart[THR] = (unsigned char)ch;
}

void halt(int code) {
  *test = code ? (0x3333u | ((u32)code << 16)) : 0x5555u;
  for (;;);
}
