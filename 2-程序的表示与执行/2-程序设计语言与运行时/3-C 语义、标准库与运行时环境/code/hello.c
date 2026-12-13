/* 交给标准库来写的同一句话，用来和第 0 步的 s0.c 比大小。
   cc -std=c11 -O2 -o hello hello.c            动态链接
   cc -std=c11 -O2 -static -o hellos hello.c   静态链接 */
#include <stdio.h>

int main(void) {
  printf("这一行经过了标准库\n");
  return 0;
}
