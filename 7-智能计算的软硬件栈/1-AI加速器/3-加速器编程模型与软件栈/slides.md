# 加速器编程模型与软件栈

## 程序看得见的那一部分硬件

<!-- 大纲 抽象硬件模型与异构编程 -->

::: {.并排 left=58%}
![](fig/model.svg){width=100%}

```c
void run(int argc, char **argv) {
  (void)argc, (void)argv;
  Queue *q = queue_create();
  launch(conv, (Dim){ .tasks = 1, .cores = 1 }, NULL, q);
  queue_sync(q);
}
```
:::

抽象硬件模型保留层次、并行度、存储分块与同步边界，把每一层的数量和容量参数化。主机准备数据、下发核函数、等队列，设备负责全部计算。

## 一条语句对应一个硬件动作

::: 上下
![](fig/inst.svg){width=96%}

```c
      for (int cis = 0; cis < TCI; cis += N)
        for (int ky = 0; ky < KH; ky++)
          for (int kx = 0; kx < KW; kx++) {
            __wload(&nwt[IDX_W(0, ky, kx, cis)], KH * KW * TCI, TCO);
            __mma(nout, &nin[IDX_I(ky, kx, cis)], TP, TP, IW * TCI, TCI, TCO,
                  !(cis == 0 && ky == 0 && kx == 0));
          }
```
:::

硬件还是上一小节第 5 步那一台，分块也没动，只是手写的 C 循环换成了一组内建函数。核函数 62184 拍、片外访存 399360 字节，与上一小节第 3 步逐拍逐字节相同。

## 一行代码决定谁做哪一份

<!-- 大纲 核函数编程与运行时管理 -->

::: 上下
![](fig/task.svg){width=80%}

```c
  for (int co_t = 0; co_t < NCO; co_t++)
    for (int p_t = 0; p_t < NP; p_t++) {
      if ((how == 'c' ? co_t : p_t) % taskDim != taskId) continue;
      if (co_t != last_w) load_w(last_w = co_t);
      if (p_t != last_i) load_i(last_i = p_t);
```
:::

主机给出任务规模与占用的核数，核函数用 `taskId` 与 `taskDim` 取自己那一份活；四个任务跑在两个核上是 35800 拍。

## 三块便笺写进程序，容量在编译期检查

::: 上下
![](fig/space.svg){width=70%}

```c
__nram__ int32_t nin[IBLK];
__wram__ int32_t nwt[WBLK];
__oram__ int32_t nout[OBLK];

// 便笺装不下就在编译期报错，而不是运行时算错或者越界。
_Static_assert(sizeof nin <= NRAM_SIZE, "input tile does not fit in NRAM");
_Static_assert(sizeof nwt <= WRAM_SIZE, "weight tile does not fit in WRAM");
_Static_assert(sizeof nout <= ORAM_SIZE, "output tile does not fit in ORAM");
```
:::

C 的指针不带地址空间，而数据放在哪一级存储正是决定性能的信息。分块边长改成 28 时一条矩阵指令能流过 784 个位置，可是便笺装不下，编译器当场报错。

## 同步放在哪一行决定流水成不成立

::: 上下
![](fig/pipe.svg){width=82%}

```c
  for (int j = 0; j < nseq; j++) {
    if (j + 1 < nseq) stage(j + 1);
    compute(j);
    __sync_io();
    drain(j);
  }
```
:::

同步放在计算之后，它等的是计算开始前就发出的那些搬运，62184 拍降到 37332 拍，只比上一小节第 4 步多 128 拍。

## 把分块参数交给调优器

<!-- 大纲 调优、算子库与图层运行时 -->

::: {.并排 left=52%}
![](fig/tune.svg){width=100%}

```python
def sweep():
    build()
    out = []
    for cfg in itertools.product(ORDERS, TCO, TP, TCI):
        got = measure(cfg)
        if got is not None:
            out.append((cfg, *got))
    out.sort(key=lambda r: r[1])
    return out
```
:::

四个旋钮扫出 96 个配置，装得下的 72 个里最好 37332 拍、最差 217226 拍，相差 5.8 倍。最优的那一组与前两小节手工推出来的一模一样，再往下走就是算子库。

## 融合：中间结果不出片

::: 上下
![](fig/fuse.svg){width=72%}

```c
  __relu(out, out, (long)OBLK);
  __maxpool(pool, out, TP, TP, TCO);
```
:::

卷积接激活接池化，三次启动要 69084 拍、705024 字节，融合成一个核函数是 30532 拍、303616 字节。两条队列各算一半反而更慢，因为瓶颈是那一个片外端口。

## 智能计算软件栈的分层

<!-- 大纲 软件栈与生态差距 -->

![](fig/stack.svg){width=72%}

换一家芯片，设备侧语言要重新定义，编译器要重写，算子库里几百个算子要重新实现和调优，通信库、图编译器与框架后端都要再做一遍。

## 静态编排与动态掩盖

![](fig/gap.svg){width=68%}

搬运与计算能不能重叠，在专用架构上取决于程序把同步放在哪一行，能依据的只有编译期的信息；图形处理器让硬件在运行时交错线程束，气泡由硬件填上，代价是多一套调度开销。
