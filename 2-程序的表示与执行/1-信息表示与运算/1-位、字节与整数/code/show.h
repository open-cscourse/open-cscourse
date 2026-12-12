/* 本小节各步共用的小工具：把一段内存的字节原样打印出来。 */
#ifndef SHOW_H
#define SHOW_H
#include <stddef.h>

/* 把 p 指向的 n 个字节按十六进制逐个打印，中间用逗号隔开。 */
void show_bytes(const void *p, size_t n);
/* 把一个字节的八个位从高到低打印出来。 */
void show_bits(unsigned char b);

#endif
