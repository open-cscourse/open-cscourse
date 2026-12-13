/* 第 2 步：在三样平台相关的例程之上，用架构无关的 printf 与 malloc 做点事。
   这个 main 里没有一个地址常数，它换一个平台重编一次就能跑。 */
#include "platform.h"

void heap_init(u64 mem_end);

int kmain(void) {
  heap_init(0x88000000UL);              /* 这台机器有 128 MiB 内存，暂且写死 */
  print("heap  = %p .. %p\n", (u64)heap.start, (u64)heap.end);
  int *a = malloc(64 * sizeof(int));
  char *s = malloc(32);
  for (int i = 0; i < 64; i++) a[i] = i * i;
  for (int i = 0; i < 32; i++) s[i] = 0;
  print("a     = %p  a[63] = %d\n", (u64)a, a[63]);
  print("s     = %p  间隔 %lu 字节\n", (u64)s, (u64)((char *)s - (char *)a));
  print("十六进制 %x %lx，字符 %c，字符串 %s\n", 48879u, 0xdeadbeefUL, 'Z', "ok");
  halt(0);
  return 0;
}
