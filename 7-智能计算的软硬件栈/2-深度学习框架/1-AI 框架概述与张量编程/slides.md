# AI 框架概述与张量编程

## 人工智能框架在软硬件栈中的定位

<!-- 大纲 框架在栈里的位置 -->

![](fig/stack.svg){width=54%}

第 6 章确立了模型的数学表达，7.1 阐述了计算硬件的体系结构。人工智能框架位于二者之间，向上提供张量、模块与训练循环等编程抽象，向下借助设备抽象与算子分派将计算调度至具体硬件。

## 朴素实现暴露出的三类代表性局限

```c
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
```

直接利用一维数组与显式循环虽能训练两层异或网络，却至少在三类代表性问题上暴露出显著局限，即形状与线性下标硬编码、前向与手写反向强耦合、计算逻辑与 CPU 主机硬件强绑定。

## 张量以连续缓冲区配合元数据分离视图与存储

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

张量将逻辑下标到物理下标的映射规则存入元数据，使物理位置等于起始偏移量与各维下标和步长的内积。转置与切片仅改写少量整型字段，无需搬运底层数据。

## 零步长广播避免算子膨胀与数据复制

::: 上下
![](fig/view.svg){width=94%}

```c
  for (long k = 0; k < n; k++, t_step(c, idx)) {
    float x = A[t_at(a, idx)], y = B[t_at(b, idx)];
    C[t_at(c, idx)] = mul ? x * y : x + y;
  }
```
:::

将长度为 1 的维度步长置零即可在零拷贝条件下将其扩展至目标长度。按元素算子只需维护一份通用多步长循环，无需为广播编写特判分支。

## 非连续视图的性能代价与紧凑化权衡

::: 上下
![](fig/compact.svg){width=62%}

```c
  const float *A = (const float *)a->buf + a->offset;
  const float *Bp = (const float *)b->buf + b->offset;
  float *C = (float *)c->buf + c->offset;
  long n = t_numel(c);
  for (long k = 0; k < n; k++) C[k] = A[k] + Bp[k];
```
:::

2048 阶矩阵加法中，转置视图耗时 150 毫秒，连续视图 36 毫秒，线性快路径仅 4.3 毫秒。单次紧凑化耗时 85 毫秒，重用一次以上即可收回拷贝成本。

## 模块、优化器与完整训练循环的接口分工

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

模块统一封装参数、缓冲区与前向逻辑，优化器仅面向参数与梯度列表独立维护更新状态。本节采用手写反向并借助数值差分验证，7.2.2 将以自动微分替代手工求导。

## 设备内存池与算子二级分派机制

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

算子调用先按算子标识与设备查表完成一级分派，再按元素数据类型完成二级分派。接入新硬件只需补全分派表对应列并提供独立内存池，无需改动模型代码。

## 主流框架定位与大模型软件栈分工

<!-- 大纲 主流框架与大模型软件栈 -->

![](fig/llmstack.svg){width=86%}

预训练、后训练与推理服务三类上层系统建立在通用编程框架之上。框架自身逐渐收敛为张量编排层，性能关键算子则下沉至编译器与专用核函数。
