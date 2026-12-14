// 建在张量之上的两层网络：参数、前向、反向和一步更新。t3.c 与 t4.c 都用它。
#ifndef NET_H
#define NET_H
#include "tensor.h"

#define B 4   // 一批样本数
#define I 2   // 输入特征数
#define H 8   // 隐藏层宽度
#define O 1   // 输出数

typedef struct {
  Tensor w1, b1, w2, b2;      // 参数：两层的权重与偏置
  Tensor gw1, gb1, gw2, gb2;  // 与参数一一对应的梯度
  Tensor x, t, z, a, y, d;    // 输入、标签，以及前向算出、反向要用的中间张量
  Tensor dz, da, g, ones;
} Net;

void  net_init(Net *n, Dev dev);
float net_forward(Net *n);         // 返回这一批的均方误差
void  net_backward(Net *n);
void  net_sgd(Net *n, float lr);
void  net_free(Net *n);

#endif
