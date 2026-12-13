/* 平台实现之一：qemu virt 机器上没有固件的那条路，内核自己是机器模式下的第一段代码，
   串口与复位设备由内核直接读写。地址先写死成这台机器的值，第 6 步改为从设备树问出来。 */
#include "platform.h"

static volatile unsigned char *uart = (volatile unsigned char *)0x10000000UL;
static volatile u32 *test = (volatile u32 *)0x00100000UL;

enum { THR = 0, IER = 1, FCR = 2, LCR = 3, LSR = 5 };   /* 16550 的寄存器编号 */

extern char _end[];
struct heap heap = { 0, 0 };

/* 按设备树给出的基地址与输入时钟把串口配成 8 位、无校验、一位停止位。
   分频值等于输入时钟除以波特率的十六倍，这是 16550 的固定规矩。 */
void uart_init(u64 base, u32 clock, u32 baud) {
  uart = (volatile unsigned char *)base;
  u32 div = clock / (16 * baud);
  uart[LCR] = 0x80;                     /* 打开分频锁存器 */
  uart[THR] = (unsigned char)(div & 0xff);
  uart[IER] = (unsigned char)(div >> 8);
  uart[LCR] = 0x03;                     /* 关掉锁存器，8 位数据位、一位停止位 */
  uart[FCR] = 0x07;                     /* 开收发队列并清空 */
}

void putch(char ch) {
  while (!(uart[LSR] & 0x20));          /* 等发送保持寄存器空出来 */
  uart[THR] = (unsigned char)ch;
}

void halt(int code) {
  /* 写 0x5555 是正常下电，写 0x3333 加上左移 16 位的状态码是带错误码的终止，
     qemu 把这个状态码当作自己的退出码交给外面的 shell。 */
  *test = code ? (0x3333u | ((u32)code << 16)) : 0x5555u;
  for (;;);
}

void test_init(u64 base) { test = (volatile u32 *)base; }

void heap_init(u64 mem_end) {
  heap.start = (void *)(((u64)_end + 15) & ~15UL);
  heap.end = (void *)mem_end;
}
