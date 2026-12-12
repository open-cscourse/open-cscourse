/* 第 2 步用到的两个变体，和 nn.c 里的 layer1 算同一件事 */
#ifndef ARR_H
#define ARR_H
#include "nn.h"
void layer1p(const int *const w[HID], const int b[HID], const int x[IN], int y[HID]);
void layer1v(int n, const int w[][n], const int b[HID], const int x[IN], int y[HID]);
#endif
