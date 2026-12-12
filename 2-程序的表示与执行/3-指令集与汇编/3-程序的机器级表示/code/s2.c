/* 第 2 步：二维数组、指针数组与行长到运行时才知道的二维数组，算出来的东西一样，
   取一行首地址的办法不一样。 */
#include <stdio.h>
#include "arr.h"
#include "nn.h"
#include "trace.h"

int main(void) {
  /* 指针数组：四个指针，各自指向一行。四行在这里恰好仍然连续，但类型不再要求它们连续 */
  const int *wp[HID] = {w1[0], w1[1], w1[2], w1[3]};
  int h0[HID], hp[HID], hv[HID];

  trace_begin((const void *)layer1, 256);
  layer1(w1, b1, x0, h0);
  long n0 = trace_end();
  trace_begin((const void *)layer1p, 256);
  layer1p(wp, b1, x0, hp);
  long np = trace_end();
  trace_begin((const void *)layer1v, 256);
  layer1v(IN, (const int(*)[IN])w1, b1, x0, hv);
  long nv = trace_end();

  int same = 1;
  for (int i = 0; i < HID; i++) same = same && h0[i] == hp[i] && h0[i] == hv[i];
  printf("same=%d h=%d,%d,%d,%d\n", same, h0[0], h0[1], h0[2], h0[3]);
  printf("insns array=%ld ptr=%ld vla=%ld\n", n0, np, nv);
  printf("bytes w1=%zu wp=%zu wp_and_rows=%zu\n",
         sizeof w1, sizeof wp, sizeof wp + sizeof w1);
  /* 指针数组的行可以指向任何地方，这里把第 1 行与第 2 行换过来，结果就跟着换 */
  const int *swapped[HID] = {w1[0], w1[2], w1[1], w1[3]};
  layer1p(swapped, b1, x0, hp);
  printf("swapped=%d,%d,%d,%d\n", hp[0], hp[1], hp[2], hp[3]);
  return 0;
}
