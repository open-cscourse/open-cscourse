// 第 4 步：同一段模型代码换一台设备去跑。设备在建张量时就定下来，算子由分派表找到，
// 缓冲区由该设备的分配器给。网络代码一个字也不改，损失与第 3 步逐位相同。
#include "net.h"
#include <stdio.h>
#include <math.h>

static long acc_elems;                         // 这台假想加速器一共处理了多少个元素

static void acc_add(const Tensor *a, const Tensor *b, Tensor *c) {
  acc_elems += t_numel(c);                     // 真实设备在这里下发一个核函数，这里只记账
  t_ewise_f32(a, b, c, 0);
}

static void acc_mul(const Tensor *a, const Tensor *b, Tensor *c) {
  acc_elems += t_numel(c);
  t_ewise_f32(a, b, c, 1);
}

static float run(Dev dev) {                    // 完全相同的训练循环，只有设备这一个参数不同
  Net n;
  net_init(&n, dev);
  float loss = 0;
  for (int it = 0; it < 1000; it++) {
    loss = net_forward(&n);
    net_backward(&n);
    net_sgd(&n, 0.1f);
  }
  net_free(&n);                                // 缓冲区还给该设备的池子，下一轮直接复用
  return loss;
}

int main(void) {
  t_boot();
  printf("acc_add_before=%s ", t_has(OP_ADD, ACC) ? "yes" : "no");
  t_register(OP_ADD, ACC, acc_add);            // 接入新设备时只需向分派表的对应列注册各算子实现
  t_register(OP_MUL, ACC, acc_mul);
  printf("acc_add_after=%s\n", t_has(OP_ADD, ACC) ? "yes" : "no");

  long new0 = t_alloc_new;
  float l_cpu = run(CPU);
  long new_cpu = t_alloc_new - new0, hit_cpu = t_alloc_hit;
  float l_acc = run(ACC);
  long new_acc = t_alloc_new - new0 - new_cpu;
  float l_again = run(CPU);                    // 第三轮在 CPU 上重来，缓冲区应当全部来自池子
  long new_3rd = t_alloc_new - new0 - new_cpu - new_acc;

  printf("loss_cpu=%.2e loss_acc=%.2e same=%s calls_cpu=%ld calls_acc=%ld acc_elems=%ld\n",
         (double)l_cpu, (double)l_acc, l_cpu == l_acc ? "yes" : "no",
         t_calls[CPU], t_calls[ACC], acc_elems);
  printf("alloc_cpu=%ld alloc_acc=%ld alloc_3rd=%ld hit_cpu=%ld reuse=%s repeat=%s\n",
         new_cpu, new_acc, new_3rd, hit_cpu, new_3rd == 0 ? "yes" : "no",
         l_again == l_cpu ? "yes" : "no");
  return 0;
}
