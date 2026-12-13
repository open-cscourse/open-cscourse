/* 上一小节攒出来的裸机运行时库，原样拿过来用：下面三样与平台有关，
   print 与 malloc 只用这三样写成。本小节在它上面加特权级与陷入。 */
#ifndef PLATFORM_H
#define PLATFORM_H

typedef unsigned long u64;
typedef unsigned int u32;

#define UART_BASE 0x10000000UL        /* 上一小节从设备树里问出来的串口地址 */

struct heap { void *start, *end; };   /* 可用堆区的两端，左闭右开 */

extern struct heap heap;              /* 标出可用堆区 */
void putch(char ch);                  /* 输出一个字符 */
void halt(int code);                  /* 终止机器，code 是退出状态 */

void print(const char *fmt, ...);     /* 架构无关：只用 putch 写成 */
void *malloc(u64 size);               /* 架构无关：只在 heap 里切 */

#endif
