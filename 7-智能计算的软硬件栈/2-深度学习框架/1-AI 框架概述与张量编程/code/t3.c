// 第 3 步：在张量之上搭出参数、前向、反向、更新四样东西，训练循环就是把它们按次序叫一遍。
// 先用数值微分核对手写的反向是否算对，再跑一千步看损失落到哪里。
#include "net.h"
#include <stdio.h>
#include <math.h>

// 梯度检查：把某个参数加减一个小量各算一遍损失，差商应当与反向算出的梯度相符
static float gradcheck(Net *n) {
  net_forward(n);
  net_backward(n);
  float worst = 0;
  const float eps = 1e-3f;
  Tensor *ps[] = { &n->w1, &n->b1, &n->w2, &n->b2 };
  Tensor *gs[] = { &n->gw1, &n->gb1, &n->gw2, &n->gb2 };
  for (int p = 0; p < 4; p++)
    for (int i = 0; i < ps[p]->shape[0]; i++)
      for (int j = 0; j < ps[p]->shape[1]; j++) {
        float save = t_get(ps[p], i, j);
        t_set(ps[p], i, j, save + eps); float lp = net_forward(n);
        t_set(ps[p], i, j, save - eps); float lm = net_forward(n);
        t_set(ps[p], i, j, save);
        float num = (lp - lm) / (2 * eps), ana = t_get(gs[p], i, j);
        float e = fabsf(num - ana) / (fabsf(num) + fabsf(ana) + 1e-6f);
        if (e > worst) worst = e;
      }
  return worst;
}

int main(void) {
  t_boot();
  Net n;
  net_init(&n, CPU);
  float worst = gradcheck(&n);

  net_init(&n, CPU);                           // 检查时动过参数，重来一次
  float first = 0, loss = 0;
  for (int it = 0; it < 1000; it++) {          // 训练循环：前向、反向、更新，一步一轮
    loss = net_forward(&n);
    if (it == 0) first = loss;
    net_backward(&n);
    net_sgd(&n, 0.1f);
  }
  float err = 0;
  for (int i = 0; i < B; i++) {
    float e = fabsf(t_get(&n.y, i, 0) - t_get(&n.t, i, 0));
    if (e > err) err = e;
  }
  printf("gradcheck=%.1e ok=%s loss0=%.6f loss=%.2e maxerr=%.4f converged=%s\n",
         (double)worst, worst < 1e-2f ? "yes" : "no", (double)first, (double)loss,
         (double)err, loss < 1e-4f ? "yes" : "no");
  net_free(&n);
  return 0;
}
