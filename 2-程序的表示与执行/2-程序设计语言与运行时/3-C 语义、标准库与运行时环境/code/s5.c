/* 第 5 步：抽象机与未定义行为。一个对象的值只能通过与它的有效类型相容的左值去访问，
   违反这条规则的程序，编译器有权当那两个指针互不相干。
   cc -std=c11 -O2 -o s5 s5.c            默认开启严格别名
   cc -std=c11 -O2 -fno-strict-aliasing -o s5n s5.c */
#include <stdio.h>
#include <string.h>

/* 两个指针类型互不相容，所以编译器可以认定第二次赋值动不到第一次写进去的那个 int。 */
int alias(int *i, float *f) {
  *i = 1;
  *f = 0.0f;
  return *i;
}

/* 想按另一种类型看同一串字节，合法的写法是拷贝：memcpy 的两端都是字符类型。 */
float bitcast(int bits) {
  float f;
  memcpy(&f, &bits, sizeof f);
  return f;
}

int main(void) {
  int box = 0;
  printf("alias=%d memory=%d bitcast=%g\n",
         alias(&box, (float *)&box), box, (double)bitcast(0x3f800000));
  return 0;
}
