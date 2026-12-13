/* fib.mc 的 C 版本，逐句对应。两边跑出来的输出必须逐字节相同。 */
#include <stdio.h>

static long fact(long n) {
  if (n < 2) return 1;
  return n * fact(n - 1);
}

static long fib(long n) {
  if (n < 2) return n;
  return fib(n - 1) + fib(n - 2);
}

static long fib_iter(long n) {
  long a = 0, b = 1, i = 0;
  while (i < n) {
    long t = a + b;
    a = b;
    b = t;
    i = i + 1;
  }
  return a;
}

static long gcd(long a, long b) {
  while (b != 0) {
    long t = b;
    b = a % b;
    a = t;
  }
  return a;
}

int main(void) {
  long i = 0;
  while (i < 10) {
    printf("%ld\n", fact(i));
    i = i + 1;
  }
  i = 0;
  while (i < 20) {
    printf("%ld\n", fib(i) - fib_iter(i));
    i = i + 1;
  }
  printf("%ld\n", gcd(1071, 462));
  printf("%ld\n", 2 + 3 * 4 - 10 / 5);
  return 0;
}
