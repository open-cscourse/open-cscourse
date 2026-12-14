/* 对齐要求到底是谁在管：这个程序只做一次 32 字节对齐的向量装载。
   命令行给出的偏移量是 0 时地址对齐，是 1 时差 8 个字节。
   这里用内联汇编直接写出 vmovapd，是为了绕开编译器——同样的内建函数
   _mm256_load_pd 在编译器看得出地址没对齐时会被换成不要求对齐的指令。*/
#include <stdio.h>
#include <stdlib.h>

static double buf[32] __attribute__((aligned(64)));

int main(int argc, char **argv) {
  long off = argc > 1 ? atol(argv[1]) : 0;
  printf("off=%ld addr_mod_32=%ld\n", off, (long)((unsigned long)(buf + off) % 32));
  fflush(stdout);
  __asm__ volatile("vmovapd (%0), %%ymm0" : : "r"(buf + off) : "ymm0");
  printf("loaded=1\n");
  return 0;
}
