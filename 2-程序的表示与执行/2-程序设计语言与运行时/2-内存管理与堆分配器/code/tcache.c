/* 在真实的 glibc 上观察它的每线程缓存：分配同一大小的 n 个块再全部释放，然后重新分配，
   数一数开头有几个是按后进先出的顺序原样还回来的。编译器与 libc 的版本由测试脚本打印。 */
#include <stdio.h>
#include <stdlib.h>
#include <gnu/libc-version.h>

#define N 16

/* 释放 N 个同样大小的块，再重新分配 N 次，返回开头那一段“原样按后进先出还回来”的长度：
   第一次分配取回的是第 j 个块，就接着看第二次是不是第 j−1 个，依此类推。 */
static int lifo_run(size_t size) {
  void *a[N], *b[N];
  int j = -1, k = 0;
  for (int i = 0; i < N; i++) a[i] = malloc(size);
  for (int i = 0; i < N; i++) free(a[i]);         /* 按下标从小到大释放 */
  for (int i = 0; i < N; i++) b[i] = malloc(size);
  for (int i = 0; i < N; i++) if (b[0] == a[i]) j = i;
  while (j - k >= 0 && k < N && b[k] == a[j - k]) k++;
  for (int i = 0; i < N; i++) free(b[i]);
  return k;
}

int main(void) {
  printf("libc=%s ", gnu_get_libc_version());     /* 先让 stdio 把自己的缓冲区分配掉 */
  fflush(stdout);
  int r48 = lifo_run(48);
  int r1032 = lifo_run(1032);                     /* 每线程缓存覆盖的最大请求 */
  int r1033 = lifo_run(1033);                     /* 再大一个字节就落到别的桶里 */
  int r4096 = lifo_run(4096);
  printf("lifo48=%d lifo1032=%d lifo1033=%d lifo4096=%d\n", r48, r1032, r1033, r4096);
  return 0;
}
