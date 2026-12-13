/* 小语言的运行时：print 语句编成一条对 mc_print 的调用，由这里实现。 */
#include <stdio.h>

void mc_print(long v) {
  printf("%ld\n", v);
}
