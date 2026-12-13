/* 架构无关的一层：这两个函数只用到 putch 和 heap，不知道自己跑在哪台机器上。 */
#include <stdarg.h>
#include "platform.h"

static void puts_(const char *s) { while (*s) putch(*s++); }

static void putu(u64 v, unsigned base, int width) {
  char buf[24];
  int n = 0;
  do { buf[n++] = "0123456789abcdef"[v % base]; v /= base; } while (v);
  while (n < width) buf[n++] = '0';
  while (n) putch(buf[--n]);
}

/* 支持 %c %s %d %u %x %p 与长度前缀 l，够内核自己打印状态用。 */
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

/* 最小的分配器：从堆区低端往上推，不回收。够内核初始化阶段用。 */
static char *brk;

void *malloc(u64 size) {
  if (!brk) brk = heap.start;
  char *p = (char *)(((u64)brk + 15) & ~15UL);
  if (p + size > (char *)heap.end) return 0;
  brk = p + size;
  return p;
}
