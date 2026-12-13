/* arr.mc 的 C 版本，逐句对应。 */
#include <stdio.h>

int main(void) {
  long sieve[50], a[8], i, j;
  for (i = 0; i < 50; i++) sieve[i] = 1;
  for (i = 2; i * i < 50; i++)
    if (sieve[i] == 1)
      for (j = i * i; j < 50; j += i) sieve[j] = 0;
  for (i = 2; i < 50; i++)
    if (sieve[i] == 1) printf("%ld\n", i);

  long init[8] = { 42, 7, 19, 3, 25, 11, 1, 33 };
  for (i = 0; i < 8; i++) a[i] = init[i];
  for (i = 0; i < 8; i++)
    for (j = 0; j < 7 - i; j++)
      if (a[j] > a[j + 1]) {
        long t = a[j];
        a[j] = a[j + 1];
        a[j + 1] = t;
      }
  for (i = 0; i < 8; i++) printf("%ld\n", a[i]);
  return 0;
}
