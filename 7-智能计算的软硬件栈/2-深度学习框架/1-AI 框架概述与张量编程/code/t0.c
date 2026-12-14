// 不借助框架抽象的两层全连接网络实现，使用一维数组与显式循环完成异或任务的训练。
#include <stdio.h>
#include <math.h>

#define B 4   // 批大小，对应异或真值表的四个样本
#define I 2   // 输入层特征维度
#define H 8   // 隐藏层神经元数量
#define O 1   // 输出层维度

static float w1[I * H], b1[H], w2[H * O], b2[O];
static float gw1[I * H], gb1[H], gw2[H * O], gb2[O];
static float z[B * H], a[B * H], y[B * O], d[B * O], da[B * H], dz[B * H];
// 输入矩阵 x 形状为 B×I，目标向量 t 形状为 B×O，按行主序展平为一维数组
static const float x[B * I] = { 0, 0, 0, 1, 1, 0, 1, 1 };
static const float t[B * O] = { 0, 1, 1, 0 };

static float forward(void) {
  for (int i = 0; i < B; i++)
    for (int j = 0; j < H; j++) {
      // 按行主序手动计算二维逻辑坐标 (i, j) 在一维数组中的线性偏移
      float s = b1[j];
      for (int k = 0; k < I; k++) s += x[i * I + k] * w1[k * H + j];
      z[i * H + j] = s;
      a[i * H + j] = tanhf(s);
    }
  float loss = 0;
  for (int i = 0; i < B; i++)
    for (int j = 0; j < O; j++) {
      float s = b2[j];
      for (int k = 0; k < H; k++) s += a[i * H + k] * w2[k * O + j];
      y[i * O + j] = s;
      float e = s - t[i * O + j];
      loss += e * e;
      d[i * O + j] = 2.0f * e / (B * O);
    }
  return loss / (B * O);
}

static void backward(void) {
  for (int k = 0; k < H * O; k++) gw2[k] = 0;
  for (int j = 0; j < O; j++) gb2[j] = 0;
  for (int i = 0; i < B; i++)
    for (int j = 0; j < O; j++) {
      gb2[j] += d[i * O + j];
      for (int k = 0; k < H; k++) gw2[k * O + j] += a[i * H + k] * d[i * O + j];
    }
  for (int i = 0; i < B; i++)
    for (int k = 0; k < H; k++) {
      float s = 0;
      for (int j = 0; j < O; j++) s += d[i * O + j] * w2[k * O + j];
      da[i * H + k] = s;
      dz[i * H + k] = s * (1.0f - a[i * H + k] * a[i * H + k]);
    }
  for (int k = 0; k < I * H; k++) gw1[k] = 0;
  for (int j = 0; j < H; j++) gb1[j] = 0;
  for (int i = 0; i < B; i++)
    for (int j = 0; j < H; j++) {
      gb1[j] += dz[i * H + j];
      for (int k = 0; k < I; k++) gw1[k * H + j] += x[i * I + k] * dz[i * H + j];
    }
}

static unsigned seed = 1;
static float rnd(void) {
  seed = seed * 1103515245u + 12345u;
  return (float)((seed >> 16) & 0x7fff) / 16384.0f - 1.0f;
}

int main(void) {
  for (int k = 0; k < I * H; k++) w1[k] = rnd();
  for (int k = 0; k < H * O; k++) w2[k] = rnd();
  float lr = 0.1f, first = 0, loss = 0;
  for (int it = 0; it < 1000; it++) {
    loss = forward();
    if (it == 0) first = loss;
    backward();
    for (int k = 0; k < I * H; k++) w1[k] -= lr * gw1[k];
    for (int j = 0; j < H; j++) b1[j] -= lr * gb1[j];
    for (int k = 0; k < H * O; k++) w2[k] -= lr * gw2[k];
    for (int j = 0; j < O; j++) b2[j] -= lr * gb2[j];
  }
  float err = 0;
  for (int i = 0; i < B; i++) {
    float e = fabsf(y[i * O] - t[i * O]);
    if (e > err) err = e;
  }
  printf("loss0=%.6f loss=%.2e maxerr=%.4f converged=%s\n", (double)first, (double)loss,
         (double)err, loss < 1e-4f ? "yes" : "no");
  return 0;
}
