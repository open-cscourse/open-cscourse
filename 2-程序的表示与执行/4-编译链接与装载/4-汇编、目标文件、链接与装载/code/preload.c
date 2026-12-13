/* 库打桩：预加载这个共享库之后，程序里每一次 malloc 都先落到这里。
   真正的 malloc 用 RTLD_NEXT 从后面的库里找出来，否则就是无穷递归。 */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <stddef.h>
#include <stdio.h>

static long total, count;

void *malloc(size_t n) {
  static void *(*real)(size_t);
  if (!real) real = dlsym(RTLD_NEXT, "malloc");
  count++;
  total += (long)n;
  fprintf(stderr, "[第 %ld 次 malloc(%zu)，累计 %ld 字节]\n", count, n, total);
  return real(n);
}
