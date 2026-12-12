/* 第 4 步：把激活函数改成一个传进来的函数指针，于是隐藏层的循环状态必须跨越一次调用。
   这些状态只能放在被调用者保存寄存器里，谁来保存就成了一件要紧的事。 */
#include "save.h"

void layer1_act(const int w[HID][IN], const int b[HID], const int x[IN], int y[HID],
                int (*act)(int)) {
  for (int i = 0; i < HID; i++) {
    int acc = 0;
    for (int j = 0; j < IN; j++) acc += w[i][j] * x[j];
    y[i] = act((acc >> SHIFT) + b[i]);   // i、w、b、x、y、act 都要活过这次调用
  }
}
