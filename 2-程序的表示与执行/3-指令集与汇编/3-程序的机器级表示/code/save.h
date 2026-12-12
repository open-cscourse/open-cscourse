/* 第 4 步用到的东西。act_polite 与 act_rude 都是手写的汇编，算的是同一个 ReLU，
   区别只在要不要把用掉的被调用者保存寄存器还回去。 */
#ifndef SAVE_H
#define SAVE_H
#include "nn.h"
void layer1_act(const int w[HID][IN], const int b[HID], const int x[IN], int y[HID],
                int (*act)(int));
int act_polite(int v);
int act_rude(int v);
long probe_rbx(int (*f)(int));
#endif
