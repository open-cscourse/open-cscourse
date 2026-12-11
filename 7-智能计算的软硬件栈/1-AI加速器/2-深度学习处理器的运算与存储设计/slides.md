# 深度学习处理器的运算与存储设计

## 操作数全部来自片外时，阵列在等数据

<!-- 大纲 运算单元的周期级设计 -->

::: {.并排 left=54%}
![](fig/offchip.svg){width=100%}

```c
            for (int ci0 = 0; ci0 < CI; ci0 += N) {
              fetch((long)N * N * ELEM);
              fetch((long)TP * TP * N * ELEM);
              fetch((long)TP * TP * N * ELEM);
              mma(y0, x0, co0, ky, kx, ci0);
              fetch((long)TP * TP * N * ELEM);
              ctrl(4);
            }
```
:::

一条矩阵指令做 12544 次乘加，阵列忙 49 拍，它的 10432 个字节却要占住端口 652 拍。算术强度只有 1.20，每周期 17.79 次乘加。

## 向量乘加单元的延迟与吞吐

::: 上下
![](fig/vmac.svg){width=76%}

```c
  long t = issue + 1;
  if (ready[u] > t) {
    stall += ready[u] - t;
    t = ready[u];
  }
  issue = t;
  ready[u] = t + LAT;
```
:::

16 个乘法器、四级加法树和一级累加组成 6 级流水线，每拍都能接收一条新指令，但一条指令的结果要 6 拍之后才回到部分和寄存器。

## 用几个累加器把流水线填满

::: {.并排 left=52%}
![](fig/pipeline.svg){width=100%}

```c
        for (int ky = 0; ky < KH; ky++)
          for (int kx = 0; kx < KW; kx++)
            for (int ci = 0; ci < CI; ci += N)
              for (int u = 0; u < U; u++)
                vmac(u, &ifm[yo + ky][xo + kx][ci], &wgt[co0 + u][ky][kx][ci]);
        for (int u = 0; u < U; u++) ofm[yo][xo][co0 + u] = acc[u];
```
:::

一个输出元素要连着累加 18 次，只用一个累加器时每 6 拍才发得出一条指令，每周期 2.67 次乘加；轮流写八个累加器，停顿降到零，每周期 16 次乘加。

## 脉动阵列逐拍的填充与排空

::: {.并排 left=44%}
![](fig/systolic.svg){width=100%}

```c
  for (long t = 0; t < L + 2 * n - 2; t++) {
    for (int r = 0; r < n; r++) {
      long k = t - r;
      x[r][0] = (k >= 0 && k < L) ? vec(k)[r] : 0;
    }
    for (int c = 0; c < n; c++) p[0][c] = 0;
    for (int c = 0; c < n; c++) {
      long k = t - (n - 1) - c;
      int32_t v = p[n - 1][c] + x[n - 1][c] * w[n - 1][c];
      if (k < 0 || k >= L) continue;
      ofm[y0 + (int)(k / TP)][x0 + (int)(k % TP)][co0 + c] += v;
      st.macs += n;
    }
    for (int r = n - 1; r > 0; r--)
      for (int c = 0; c < n; c++)
        p[r][c] = p[r - 1][c] + x[r - 1][c] * w[r - 1][c];
    for (int c = n - 1; c > 0; c--)
      for (int r = 0; r < n; r++) x[r][c] = x[r][c - 1];
    st.cyc[C_MAC]++;
```
:::

输入每拍向右走一格，部分和每拍向下走一格，第 k 个输入向量的全部结果要到第 k+2n−2 拍才流完。一条指令的 L+3n+2 拍里只有 L 拍在出结果。

## 流式长度要远大于阵列边长

![](fig/tile.svg){width=58%}

16×16 的阵列在 7×7 的输出块上利用率只有 49.5%，换成整张特征图就到 94.0%。TPU v1 敢用 256×256，靠的是推理负载一条指令能流过几千行。

## 向量单元与激活函数的硬件计算

![](fig/vector.svg){width=100%}

池化、归一化与激活共用一条带查找表、乘法器、加法器和比较选择器的通路。指数和双曲正切这类函数用分段直线代替，每段存一对系数，查表之后做一次乘加。

## 三块便笺与显式的搬运指令

<!-- 大纲 片上存储、双缓冲与多核 -->

::: 上下
![](fig/spad.svg){width=86%}

```c
  for (cis = 0; cis < tci; cis += N)
    for (int ky = 0; ky < KH; ky++)
      for (int kx = 0; kx < KW; kx++) {
        wload(ky, kx);
        stream((long)TP * TP, ky, kx, fresh && cis == 0 && ky == 0 && kx == 0);
        ctrl(4);
      }
```
:::

三块便笺各有自己的容量与端口，由搬运指令显式装入和写回。片外访存降到 399360 字节，但搬运的 26760 拍仍排在计算的 34848 拍前面。

## 双缓冲把搬运藏到计算后面

::: 上下
![](fig/dbuf.svg){width=70%}

```c
  int staged = 0;
  for (int j = 0; j < nseq; j++) {
    while (staged < nseq && staged <= j + nbuf - 1) stage(staged++);
    compute(j);
  }
  st.span = mx(t_dma, t_mac);
```
:::

每块便笺用两个缓冲区，算第 j 块的同时把第 j+1 块搬进来，计时改成按时间线取最后一拍。总时间 37204 拍，等于 3300 加 33120 再加 784。

## 四个核共享一个片外端口

::: 上下
![](fig/multicore.svg){width=62%}

```c
    for (int co_t = 0; co_t < NCO; co_t++)
      for (int p_t = 0; p_t < NP; p_t++)
        if ((how == 'c' ? co_t : p_t) % K == b) q->seq[q->nseq++] = (Block){ co_t, p_t, 0, 0, 0, 0 };
```
:::

算力加到四倍，时间只缩短五分之一，因为平衡点升到每字节 64 次乘加，而这个层的强度只有 19。按输出通道划分更糟，每个核都要读一遍整张输入。

## 低精度、块浮点与稀疏

<!-- 大纲 进阶优化 -->

![](fig/advanced.svg){width=100%}

位宽减半，搬运的字节数减半而乘法器的面积大致按位宽的平方缩小；一组数共享一个指数就不必对阶。跳过为零的权重要在运算单元前面加一个选数模块，非零的位置越不规则它越贵。

## 分形结构的深度学习处理器

![](fig/fractal.svg){width=96%}

每一层都由同样的局部存储器、控制器、运算器和搬运引擎加上若干个下一层的节点构成，上一层把任务切成几份交给下一层，同一份分治程序因此能在任何规模的机器上运行。
