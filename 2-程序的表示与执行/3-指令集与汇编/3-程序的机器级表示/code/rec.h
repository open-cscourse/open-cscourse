/* 第 5 步与第 6 步共用的那个一层一个神经元的深网络 */
#ifndef REC_H
#define REC_H
#include "nn.h"

#define RW 272          // 这个神经元的权重，Q8 表示 1.0625
#define RB (-8)         // 偏置，Q8 表示 -0.03125
#define RCAP (1 << 20)  // 激活的上限，定点推理里常见的饱和

extern long bottom_down, bottom_up;
int cell(int v);
int deep_down(int v, int n);
int deep_up(int v, int n);
int leaf_pick(const int *x, int k);
#endif
