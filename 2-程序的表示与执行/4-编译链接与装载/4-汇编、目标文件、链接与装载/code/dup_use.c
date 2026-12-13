/* 引用那个全局符号的一侧，顺便暴露一个只有链接器看得见的类型不匹配。 */
#include <stdio.h>

int b = 2;                       /* 先定义 b，它的地址比 a 高一些 */
int a = 1;

extern int g;
extern void bump(void);

int main(void) {
  printf("g=%d a=%d b=%d\n", g, a, b);
  bump();
  printf("g=%d a=%d b=%d\n", g, a, b);
  return 0;
}
