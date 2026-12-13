/* 配合 test.py 判断库给标准输出默认选了哪种缓冲：写一行带换行的字，然后等 300 毫秒
   再退出。换行之后立刻就能在外面读到，说明是行缓冲；要等到退出才读到，说明是全缓冲。
   cc -std=c11 -O1 -o s2b s2b.c */
#define _POSIX_C_SOURCE 200809L
#include <stdio.h>
#include <time.h>
#include <unistd.h>

int main(void) {
  printf("tty=%d\n", isatty(1));
  struct timespec nap = { 0, 300 * 1000 * 1000 };
  nanosleep(&nap, NULL);
  return 0;
}
