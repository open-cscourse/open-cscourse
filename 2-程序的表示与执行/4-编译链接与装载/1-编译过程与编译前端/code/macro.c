/* 宏只是文本替换：实参替换进去几次就求值几次。
   这里用一个带副作用的函数当实参，这样副作用的次数直接数得出来，而且不涉及未定义行为。 */
#include <stdio.h>

#define SQUARE(x) ((x) * (x))

static int calls;

static int next(void) {                        /* 每调用一次就把计数加一 */
  calls++;
  return calls;
}

static int square(int x) {
  return x * x;
}

int main(void) {
  calls = 0;
  int a = square(next());                      /* 实参先求值一次，再把值传进去 */
  printf("函数版 square(next()) = %d，next 被调用 %d 次\n", a, calls);
  calls = 0;
  int b = SQUARE(next());                      /* 展开成 ((next()) * (next())) */
  printf("宏版 SQUARE(next()) = %d，next 被调用 %d 次\n", b, calls);
  return 0;
}
