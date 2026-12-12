/* 同一个隐藏层的三种数组写法：二维数组、指针数组、行长在运行时才知道的二维数组。
   三者的计算完全一样，差别只在一行的首地址是怎么来的。 */
#include "arr.h"
#include "nn.h"

/* 行首地址由乘法算出来，整个矩阵必须连续存放 */
void layer1p(const int *const w[HID], const int b[HID], const int x[IN], int y[HID]) {
  for (int i = 0; i < HID; i++) {
    int acc = 0;
    for (int j = 0; j < IN; j++) acc += w[i][j] * x[j];
    acc = (acc >> SHIFT) + b[i];
    y[i] = acc > 0 ? acc : 0;
  }
}

/* 行长 n 到运行时才知道，于是 w[i][j] 的地址里真的出现一次乘法 */
void layer1v(int n, const int w[][n], const int b[HID], const int x[IN], int y[HID]) {
  for (int i = 0; i < HID; i++) {
    int acc = 0;
    for (int j = 0; j < n; j++) acc += w[i][j] * x[j];
    acc = (acc >> SHIFT) + b[i];
    y[i] = acc > 0 ? acc : 0;
  }
}
