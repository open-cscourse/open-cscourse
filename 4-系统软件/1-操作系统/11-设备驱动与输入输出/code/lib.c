/* 轮询式的控制台输出与停机，各步共用。按设备树给出的基地址与输入时钟配置 16550：
   分频值是输入时钟除以波特率的十六倍，写它之前要先置上分频锁存位。 */
#include <stdarg.h>
#include "dev.h"

static volatile u8 *uart = (volatile u8 *)UART_BASE;
static volatile u32 *test = (volatile u32 *)0x00100000UL;

void uart_init(void) {
  u32 div = UART_CLOCK / (16 * 115200);
  uart[R_LCR] = 0x80;
  uart[R_THR] = (u8)(div & 0xff);
  uart[R_IER] = (u8)(div >> 8);
  uart[R_LCR] = 0x03;                 /* 8 位数据位、无校验、一位停止位 */
  uart[R_FCR] = 0x07;                 /* 开收发队列并清空 */
}

void putch(char ch) {
  while (!(uart[R_LSR] & LSR_TX_IDLE));
  uart[R_THR] = (u8)ch;
}

void halt(int code) {
  *test = code ? (0x3333u | ((u32)code << 16)) : 0x5555u;
  for (;;);
}

static void puts_(const char *s) { while (*s) putch(*s++); }

static void putu(u64 v, unsigned base, int width) {
  char buf[24];
  int n = 0;
  do { buf[n++] = "0123456789abcdef"[v % base]; v /= base; } while (v);
  while (n < width) buf[n++] = '0';
  while (n) putch(buf[--n]);
}

void print(const char *fmt, ...) {
  va_list ap;
  va_start(ap, fmt);
  for (; *fmt; fmt++) {
    if (*fmt != '%') { putch(*fmt); continue; }
    int lng = 0;
    while (*++fmt == 'l') lng = 1;
    switch (*fmt) {
    case 'c': putch((char)va_arg(ap, int)); break;
    case 's': puts_(va_arg(ap, const char *)); break;
    case 'u': putu(lng ? va_arg(ap, u64) : va_arg(ap, u32), 10, 0); break;
    case 'x': putu(lng ? va_arg(ap, u64) : va_arg(ap, u32), 16, 0); break;
    case 'p': puts_("0x"); putu(va_arg(ap, u64), 16, 16); break;
    case 'd': {
      long v = lng ? va_arg(ap, long) : va_arg(ap, int);
      if (v < 0) { putch('-'); v = -v; }
      putu((u64)v, 10, 0);
      break;
    }
    default: putch(*fmt);
    }
  }
  va_end(ap);
}
