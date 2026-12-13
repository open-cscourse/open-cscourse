#include <stdio.h>
#include <stdlib.h>

#define SQUARE(x) ((x) * (x))
#define MAX_N 16

static long sum_of_squares(long n) {
  long s = 0;
  for (long i = 1; i <= n; i++)
    s += SQUARE(i);
  return s;
}

int main(void) {
  printf("%ld\n", sum_of_squares(MAX_N));
  return EXIT_SUCCESS;
}
