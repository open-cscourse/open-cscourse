#include <stdio.h>

int sum_step(int n) {
  int scale = 2 * 3;
  int step = scale + 4;
  int dead = step * 5;
  int dead2 = dead + 1;
  int acc = 0;
  int i = 0;
  while (i < n) {
    if (i < 4) {
      acc = acc + step;
    } else {
      acc = acc + 1;
    }
    i = i + 1;
  }
  return acc;
}

int main(void) {
  int cases[] = {0, 1, 3, 4, 6, 10};
  for (int k = 0; k < 6; k++) {
    printf("%d:%d\n", cases[k], sum_step(cases[k]));
  }
  return 0;
}
