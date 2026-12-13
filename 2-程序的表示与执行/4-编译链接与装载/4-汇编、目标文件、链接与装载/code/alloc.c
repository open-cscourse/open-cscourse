/* 被打桩的那个程序，源码一个字也不改。 */
#include <stdio.h>
#include <stdlib.h>

int main(void) {
  void *p = malloc(100), *q = malloc(2000);
  printf("%d\n", p != NULL && q != NULL);
  free(p);
  free(q);
  return 0;
}
