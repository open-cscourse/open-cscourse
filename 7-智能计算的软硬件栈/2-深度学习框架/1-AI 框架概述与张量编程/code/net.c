// 两层网络：前向两次矩阵乘加两次广播加法，反向由手写的四个梯度公式填出来，
// 更新由一句减法完成。同一份代码只要换掉建张量时给的设备就能换一台机器去算。
#include "net.h"
#include <math.h>

static unsigned seed = 1;
static float rnd(void) {                      // 定死的线性同余发生器，各步的初值完全一致
  seed = seed * 1103515245u + 12345u;
  return (float)((seed >> 16) & 0x7fff) / 16384.0f - 1.0f;
}

static Tensor mk(int d0, int d1, Dev dev) {
  int s[2] = { d0, d1 };
  return t_new(2, s, F32, dev);
}

void net_init(Net *n, Dev dev) {
  seed = 1;
  n->w1 = mk(I, H, dev); n->b1 = mk(1, H, dev);
  n->w2 = mk(H, O, dev); n->b2 = mk(1, O, dev);
  n->gw1 = mk(I, H, dev); n->gb1 = mk(1, H, dev);
  n->gw2 = mk(H, O, dev); n->gb2 = mk(1, O, dev);
  n->x = mk(B, I, dev); n->t = mk(B, O, dev);
  n->z = mk(B, H, dev); n->a = mk(B, H, dev); n->y = mk(B, O, dev);
  n->d = mk(B, O, dev); n->da = mk(B, H, dev); n->dz = mk(B, H, dev);
  n->g = mk(B, H, dev); n->ones = mk(1, B, dev);
  // 池子还回来的缓冲区带着上一次的数据，所以每一个参数都要显式写一遍初值
  for (int i = 0; i < I; i++) for (int j = 0; j < H; j++) t_set(&n->w1, i, j, rnd());
  for (int i = 0; i < H; i++) t_set(&n->w2, i, 0, rnd());
  for (int j = 0; j < H; j++) t_set(&n->b1, 0, j, 0.0f);
  t_set(&n->b2, 0, 0, 0.0f);
  for (int i = 0; i < B; i++) t_set(&n->ones, 0, i, 1.0f);
  const float xs[B][I] = { { 0, 0 }, { 0, 1 }, { 1, 0 }, { 1, 1 } };
  const float ts[B] = { 0, 1, 1, 0 };          // 异或：两层以下的网络学不会它
  for (int i = 0; i < B; i++) {
    for (int j = 0; j < I; j++) t_set(&n->x, i, j, xs[i][j]);
    t_set(&n->t, i, 0, ts[i]);
  }
}

float net_forward(Net *n) {
  // 偏置张量形状为 1×H 与 1×O，通过将第 0 维步长置零即可零拷贝广播至批大小 B
  Tensor b1e = t_expand(n->b1, 0, B);
  Tensor b2e = t_expand(n->b2, 0, B);
  t_matmul(&n->x, &n->w1, &n->z);
  t_call(OP_ADD, &n->z, &b1e, &n->z);
  for (int i = 0; i < B; i++)
    for (int j = 0; j < H; j++) t_set(&n->a, i, j, tanhf(t_get(&n->z, i, j)));
  t_matmul(&n->a, &n->w2, &n->y);
  t_call(OP_ADD, &n->y, &b2e, &n->y);
  float loss = 0;
  for (int i = 0; i < B; i++) {
    float e = t_get(&n->y, i, 0) - t_get(&n->t, i, 0);
    loss += e * e;
    t_set(&n->d, i, 0, 2.0f * e / (B * O));    // 损失对输出的梯度，反向从这里出发
  }
  return loss / (B * O);
}

void net_backward(Net *n) {
  Tensor aT = t_transpose(n->a, 0, 1);         // 反向传播所需的矩阵转置均通过零拷贝视图完成
  Tensor w2T = t_transpose(n->w2, 0, 1);
  Tensor xT = t_transpose(n->x, 0, 1);
  t_matmul(&aT, &n->d, &n->gw2);               // 计算第二层权重矩阵的梯度
  t_matmul(&n->ones, &n->d, &n->gb2);          // 借助全一行向量将输出误差沿批次维度求和得到偏置梯度
  t_matmul(&n->d, &w2T, &n->da);
  for (int i = 0; i < B; i++)
    for (int j = 0; j < H; j++) {
      float av = t_get(&n->a, i, j);
      t_set(&n->g, i, j, 1.0f - av * av);      // tanh 的导数
    }
  t_call(OP_MUL, &n->da, &n->g, &n->dz);
  t_matmul(&xT, &n->dz, &n->gw1);
  t_matmul(&n->ones, &n->dz, &n->gb1);
}

static void upd(Tensor *p, const Tensor *g, float lr) {
  for (int i = 0; i < p->shape[0]; i++)
    for (int j = 0; j < p->shape[1]; j++)
      t_set(p, i, j, t_get(p, i, j) - lr * t_get(g, i, j));
}

void net_sgd(Net *n, float lr) {               // 优化器独立接收参数张量与梯度张量列表并执行原地更新
  upd(&n->w1, &n->gw1, lr); upd(&n->b1, &n->gb1, lr);
  upd(&n->w2, &n->gw2, lr); upd(&n->b2, &n->gb2, lr);
}

void net_free(Net *n) {
  Tensor *all[] = { &n->w1, &n->b1, &n->w2, &n->b2, &n->gw1, &n->gb1, &n->gw2, &n->gb2,
                    &n->x, &n->t, &n->z, &n->a, &n->y, &n->d, &n->da, &n->dz, &n->g, &n->ones };
  for (size_t i = 0; i < sizeof all / sizeof *all; i++) t_release(all[i]);
}
