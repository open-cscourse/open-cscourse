/* 网络的权重、偏置与输入，以及用 C 写的参考实现。各步都链接这个文件，
   所以正文里引用的那段反汇编无论从哪一步编出来都是同一份。 */
#include "nn.h"

const int w1[HID][IN] = {
  {128, 64, -32, 96, 48, -16, 80, 32},
  {-96, 112, 64, -48, 32, 80, -64, 16},
  {64, -80, 96, 32, -112, 48, 16, -32},
  {32, 96, -64, 80, 64, -96, 48, 112},
};
const int b1[HID] = {16, -64, 32, 96};
const int w2[OUT][HID] = {
  {96, -48, 64, 32},
  {-32, 80, 48, -96},
};
const int b2[OUT] = {8, -16};
const int x0[IN] = {256, -128, 64, 192, -64, 320, 0, 96};

void layer1(const int w[HID][IN], const int b[HID], const int x[IN], int y[HID]) {
  for (int i = 0; i < HID; i++) {
    int acc = 0;
    for (int j = 0; j < IN; j++) acc += w[i][j] * x[j];  // Q8 乘 Q8 得到 Q16
    acc = (acc >> SHIFT) + b[i];                         // 回到 Q8 再加偏置
    y[i] = acc > 0 ? acc : 0;                            // ReLU
  }
}

void layer2(const int w[OUT][HID], const int b[OUT], const int x[HID], int y[OUT]) {
  for (int i = 0; i < OUT; i++) {
    int acc = 0;
    for (int j = 0; j < HID; j++) acc += w[i][j] * x[j];
    y[i] = (acc >> SHIFT) + b[i];
  }
}

void forward(const int x[IN], int y[OUT]) {
  int h[HID];                 // 隐藏层的输出，取了地址，所以只能放在栈帧上
  layer1(w1, b1, x, h);
  layer2(w2, b2, h, y);
}
