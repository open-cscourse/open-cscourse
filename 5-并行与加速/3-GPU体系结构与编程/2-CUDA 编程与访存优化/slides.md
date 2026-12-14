# CUDA 编程与访存优化

## 一层形状像 CUDA 的接口

<!-- 大纲 编程模型与三级层次 -->

::: {.并排 left=52%}
![](fig/level.svg){width=100%}

```cuda
__global__ void mm(const float *A,
    const float *B, float *C, int n) {
  int row = blockIdx.y*blockDim.y + threadIdx.y;
  int col = blockIdx.x*blockDim.x + threadIdx.x;
  if (row < n && col < n) {
    float acc = 0.0f;
    for (int k = 0; k < n; ++k)
      acc += A[row*n+k] * B[k*n+col];
    C[row*n+col] = acc;
  }
}
mm<<<grid, block>>>(dA, dB, dC, n);
```
:::

本机没有 GPU，真实 CUDA 的语法只给出不编译，可运行的是模型机上一层形状相同的接口。块与块之间必须能按任意次序执行。

## 块大小决定常驻几个块

| 线程块 | 线程束/块 | 常驻块数 | 占用率 | 卡住它的是谁 |
| --- | --- | --- | --- | --- |
| 32×32 | 32 | 2 | 1.000 | 槽位与线程数 |
| 16×16 | 8 | 8 | 1.000 | 槽位与线程数 |
| 32×4 | 4 | 16 | 1.000 | 三项同时卡在 16 个块 |
| 32×2 | 2 | 16 | 0.500 | 每个流多处理器的块数上限 |
| 20×20 | 13 | 4 | 0.812 | 槽位 |

模型机给的资源是 64 个线程束槽位、2048 个线程、32 KB 共享存储、最多 16 个块，四者里最紧的一个说了算。400 不是 32 的倍数，最后一个线程束只有一半通道有活干，指令数因此多出 13%。

## 朴素矩阵乘：一次迭代 33 个事务

<!-- 大纲 从朴素版到合并访存 -->

::: {.并排 left=55%}
![](fig/warpmap.svg){width=100%}

```c
  long row = blockIdx.x * blockDim.x + threadIdx.x;
  long col = blockIdx.y * blockDim.y + threadIdx.y;
  if (row >= g.n || col >= g.n) return;
  uint32_t acc = 0;
  for (long k = 0; k < g.n; k++) {
    uint32_t a = ld(g.a, row * g.n + k);
    uint32_t b = ld(g.b, k * g.n + col);
    acc = mad(acc, a, b);
  }
  st(g.c, row * g.n + col, acc);
```
:::

同一个线程束的 32 条通道行号各不相同，取 A 的那条指令散成 32 个事务，取 B 是广播。整层 2162688 个取数事务、2177229 个周期，发射效率只有 0.091。

## 只换下标的接法，周期数降到六分之一

::: {.并排 left=42%}
![](fig/warpmap.svg){width=100%}

```c
  long row = blockIdx.y * blockDim.y + threadIdx.y;
  long col = blockIdx.x * blockDim.x + threadIdx.x;
```
:::

要让 `threadIdx.x` 走内存上连续的那一维。取数事务从 2162688 降到 327680，周期数降到六分之一，指令数一条不差。

## 用共享存储分块

<!-- 大纲 分块、共享存储与存储体 -->

::: 上下
![](fig/tile.svg){width=78%}

```c
    uint32_t a = ld(g.a, row * g.n + k0 + threadIdx.x);
    uint32_t b = ld(g.b, (k0 + threadIdx.y) * g.n + col);
    sh_st(threadIdx.y * T + threadIdx.x, a);
    sh_st(T * T + threadIdx.y * T + threadIdx.x, b);
    __syncthreads();
    for (long k = 0; k < T; k++) {
      uint32_t x = sh_ld(threadIdx.y * T + k);
      uint32_t y = sh_ld(T * T + k * T + threadIdx.x);
      acc = mad(acc, x, y);
    }
    __syncthreads();
```
:::

两道屏障职责不同：装载后那道保证所有人都装完了才开始算，循环开头那道保证所有人都算完了才去覆盖这块共享存储。

## 分块之后瓶颈换了地方

![](fig/roof.svg){width=45%}

取数事务降了 20 倍，算术强度从 0.199 升到 3.556，周期数却只降 1.52 倍：点已经离开访存端口那条斜线，顶在发射带宽上。真机上同一个路口的下一步是线程粗化。

## 存储体冲突与填充

::: {.并排 left=58%}
![](fig/bank.svg){width=100%}

```c
    sh_st(threadIdx.x * sa + threadIdx.y, a);
    sh_st(T * sa + threadIdx.y * T + threadIdx.x, b);
```
:::

A 换成列主序，写共享存储就成了按列写。行宽 32 时 32 条通道全落在一个存储体上，周期多出 22%；行宽改成 33 就一分不差地回去了。

## 块与块之间不能互相等待

<!-- 大纲 同步、流与剖析 -->

![](fig/level.svg){width=72%}

一个块空转等另一个块，而后者还排在队列里没上场，等来的就是死锁。需要全局定序时的标准办法是用核函数边界当屏障，把计算拆成两次启动。

## 线程束内的隐式同步到哪一代为止

按《CUDA C++ Programming Guide》v10.2 计算能力 7.x 一节，Volta 的独立线程调度要求改掉三类写法：`__shfl`、`__any`、`__ballot` 要换成带 `_sync` 后缀并显式给出参与掩码的版本；任何假定线程束同步的代码都要重新检查；`__syncthreads()` 在 Pascal 及更早只做到线程束一级，自 Volta 起才真正要求块内所有未退出的线程都到达。

## 流：把拷贝藏到计算后面

![](fig/stream.svg){width=86%}

固定内存、`cudaMemcpyAsync`、不同的流，三个条件都满足才真的并发。切成 $n$ 份之后总时间约为 $\max(t_T, t_E) + \min(t_T, t_E) / n$。

## 真机上该看哪几个量

| 剖析量 | 对应本小节的哪一步 |
| --- | --- |
| 占用率 | 块大小与常驻块数 |
| 取数事务数、有效字节比例 | 合并访存 |
| 算术强度 | 共享存储分块 |
| 共享存储冲突路数 | 行宽与填充 |
| 各级缓存命中率 | 模型机省掉的那一层 |

换一家硬件时骨架不变而名字会变，最该当心的是锁步执行的那一组：CUDA 的线程束是 32 条线程，AMD 的波前则有 64 条的设计，按 32 推出来的分块对齐与归约树形状都要重算。

## 四步的账

| 写法 | 取数事务 | 算术强度 | 周期数 | 乘加每周期 |
| --- | --- | --- | --- | --- |
| 朴素，行下标接在 x 上 | 2162688 | 0.030 | 2177229 | 0.96 |
| 只换下标的接法 | 327680 | 0.199 | 329677 | 6.36 |
| 共享存储分块 | 16384 | 3.556 | 217538 | 9.64 |
| 分块但行宽撞存储体 | 16384 | 3.556 | 266060 | 7.88 |

占用率、合并、分块、存储体这四件事互相独立，可以分别量、分别修；而第一行到第二行的 6.6 倍，在源代码上完全看不出来。
