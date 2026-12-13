/* 裸机运行时库的全部接口。下面三样与平台有关，每个平台各实现一份；
   上面两样与平台无关，只用这三样写成，换平台时一个字也不用改。 */
#ifndef PLATFORM_H
#define PLATFORM_H

typedef unsigned long u64;
typedef unsigned int u32;

struct heap { void *start, *end; };   /* 可用堆区的两端，左闭右开 */

extern struct heap heap;              /* 标出可用堆区 */
void putch(char ch);                  /* 输出一个字符 */
void halt(int code);                  /* 终止机器，code 是退出状态 */

void print(const char *fmt, ...);     /* 架构无关：只用 putch 写成 */
void *malloc(u64 size);               /* 架构无关：只在 heap 里切 */

#endif
