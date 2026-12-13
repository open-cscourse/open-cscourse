/* 访问一个别处定义的全局变量。编成位置无关代码时，地址要先从全局偏移表里取出来；
   加上 HIDDEN 把符号声明成不可抢占，这一次间接又会消失。 */
#ifdef HIDDEN
extern int counter __attribute__((visibility("hidden")));
#else
extern int counter;
#endif

int bump(void) {
  return ++counter;
}
