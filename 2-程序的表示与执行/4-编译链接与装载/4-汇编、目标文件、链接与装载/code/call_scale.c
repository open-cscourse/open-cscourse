/* 调用 scale 并把结果打印出来。既用来试静态库的扫描次序，也用来看动态链接的调用路径。
   命令行上给一个地址时，就把那个地址当作全局偏移表里的一项，在调用前后各读一次。 */
#include <stdio.h>
#include <stdlib.h>

extern int scale(int x);

int main(int argc, char **argv) {
  void **got = argc > 1 ? (void **)strtoul(argv[1], NULL, 0) : NULL;
  if (got) printf("调用前 GOT = %p\n", *got);
  printf("scale(14) = %d\n", scale(14));
  if (got) printf("调用后 GOT = %p\n", *got);
  return 0;
}
