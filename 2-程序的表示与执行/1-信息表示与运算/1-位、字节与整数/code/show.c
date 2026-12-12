/* 字节打印工具。任何对象都可以被看成一串 unsigned char，这是 C 标准
   唯一允许用来逐字节检查对象表示的类型。 */
#include <stdio.h>
#include "show.h"

void show_bytes(const void *p, size_t n) {
  const unsigned char *b = p;
  for (size_t i = 0; i < n; i++) printf("%s%02x", i ? "," : "", b[i]);
}

void show_bits(unsigned char b) {
  for (int i = 7; i >= 0; i--) putchar('0' + ((b >> i) & 1));
}
