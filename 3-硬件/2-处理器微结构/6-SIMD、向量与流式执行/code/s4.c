#include <stdlib.h>
#include "vm2.h"
#include "common.h"

void saxpy(int n, float a, const float *x, float *y) {
  vsetvl(n);
  tvle(0, x);                        // v0 = x
  tvle(1, y);                        // v1 = y
  tvfmul_vf(2, 0, a);                // v2 = a * v0
  tvfadd_vv(3, 2, 1);                // v3 = v2 + v1
  tvse(3, y);
}

int main(int argc, char **argv) {
  lanes = argc > 1 ? atoi(argv[1]) : 2;
  chaining = argc > 2 ? atoi(argv[2]) : 1;
  float x[8], y[8];
  for (int i = 0; i < 8; i++) { x[i] = i; y[i] = 1; }
  saxpy(8, 2.0f, x, y);
  show("y", y, 8);
  printf("cycles=%d\n", finish);
  return 0;
}
