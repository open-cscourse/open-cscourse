# AI 框架概述与张量编程

## 模型用什么写出来，写出来之后交给谁去跑

<!-- 大纲 框架在栈里的位置 -->

![](fig/stack.svg){width=54%}

第 6 章给出模型，7.1 给出硬件，中间这一层把模型变成硬件跑得动的东西。它提供三样东西：一个装得下数据与布局的对象、一套管参数与梯度的接口、一层把计算派给硬件的机制。

## 直接用数组和循环写，三件事被写死

```c
  for (int i = 0; i < B; i++)
    for (int j = 0; j < H; j++) {
      float s = b1[j];
      for (int k = 0; k < I; k++) s += x[i * I + k] * w1[k * H + j];
      z[i * H + j] = s;
      a[i * H + j] = tanhf(s);
    }
```

这个两层网络一千步之后确实学会了异或，但它只能跑通这一个：换一种设备要重写循环，改前向要手工跟着改反向，改一次结构所有下标都要重算。

## 张量是一块缓冲区加五样元数据

<!-- 大纲 张量的表示与存储 -->

::: 上下
![](fig/strides.svg){width=62%}

```c
typedef struct {
  void *buf;
  int   ndim;
  int   shape[MAXDIM];
  int   stride[MAXDIM];
  int   offset;
  DType dtype;
  Dev   dev;
} Tensor;
```
:::

逻辑下标折算成物理下标的规则被存进对象本身，物理下标等于偏移加上各维下标与步长的内积。转置、切片与广播于是都只改这几个整数。

## 广播由把某一维的步长置零实现

::: 上下
![](fig/view.svg){width=94%}

```c
  for (long k = 0; k < n; k++, t_step(c, idx)) {
    float x = A[t_at(a, idx)], y = B[t_at(b, idx)];
    C[t_at(c, idx)] = mul ? x * y : x + y;
  }
```
:::

按元素的算子只要一份实现，按结果的形状走一遍，用三组各自的步长算出三个下标。广播在这里不需要特判，它只是某个步长恰好等于零。

## 不搬数据不等于不花代价

::: 上下
![](fig/compact.svg){width=86%}

```c
  const float *A = (const float *)a->buf + a->offset;
  const float *Bp = (const float *)b->buf + b->offset;
  float *C = (float *)c->buf + c->offset;
  long n = t_numel(c);
  for (long k = 0; k < n; k++) C[k] = A[k] + Bp[k];
```
:::

转置视图每遍 150 毫秒，连续时 36 毫秒，走上面这条全连续的快路径只要 4.3 毫秒。紧凑化抄一遍要 85 毫秒，只要这块数据被用上一遍就已经赚回来。

## 参数、前向、反向、优化器与训练循环

<!-- 大纲 模块与训练循环 -->

::: 上下
![](fig/loop.svg){width=92%}

```c
  for (int it = 0; it < 1000; it++) {
    loss = net_forward(&n);
    if (it == 0) first = loss;
    net_backward(&n);
    net_sgd(&n, 0.1f);
  }
```
:::

模块把参数与前向绑在一个对象上，优化器只认参数与梯度的对照表。反向这一步在这里是手写的并用数值微分验过，7.2.2 用自动微分替掉它。

## 一次算子调用走两次分派

<!-- 大纲 设备抽象与算子接入 -->

::: 上下
![](fig/dispatch.svg){width=78%}

```c
static void cpu_add(const Tensor *a, const Tensor *b, Tensor *c) {
  switch (c->dtype) {
    case F32: t_ewise_f32(a, b, c, 0); break;
    case I32: ewise_i32(a, b, c, 0);   break;
  }
}
```
:::

第一次按算子与设备查表，第二次按数据类型用一个 `switch` 挑实现。接一台新设备就是填满属于它的那一列，再给它一个分配器，模型代码一个字也不改。

## 框架编排，核函数吃算力

<!-- 大纲 主流框架与大模型软件栈 -->

![](fig/llmstack.svg){width=86%}

预训练、后训练与推理服务三类系统共用同一层编程框架，而矩阵乘、注意力这些吃算力的算子越来越多地交给专门写的核函数，框架只负责在正确的时刻把它们调起来。
