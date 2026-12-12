/* 全节共用的那个小网络：八个输入经过一个四神经元的隐藏层，再经过两个输出神经元。
   所有的数都是 Q8 定点数，也就是整数 v 代表实数 v / 256，两个 Q8 相乘得到 Q16，
   右移 SHIFT 位回到 Q8。隐藏层的激活函数是 ReLU，输出层不加激活。 */
#ifndef NN_H
#define NN_H

#define IN 8       // 输入向量的长度
#define HID 4      // 隐藏层的神经元个数
#define OUT 2      // 输出层的神经元个数
#define SHIFT 8    // 定点小数位数

extern const int w1[HID][IN], b1[HID];   // 隐藏层的权重与偏置
extern const int w2[OUT][HID], b2[OUT];  // 输出层的权重与偏置
extern const int x0[IN];                 // 一个固定的输入，全节都用它

/* 第一个参数写成 const int w[HID][IN]，在机器级上传过去的只是一个地址 */
void layer1(const int w[HID][IN], const int b[HID], const int x[IN], int y[HID]);
void layer2(const int w[OUT][HID], const int b[OUT], const int x[HID], int y[OUT]);
void forward(const int x[IN], int y[OUT]);

#endif
