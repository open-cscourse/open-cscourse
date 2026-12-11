# AI 芯片导论与深度学习处理器原理

## 一个卷积层要做多少次乘加，搬多少字节

<!-- 大纲 卷积层在通用处理器上的代价 -->

::: {.并排 left=52%}
![](fig/layer.svg){width=100%}

```c
  for (int co = 0; co < CO; co++)
    for (int yo = 0; yo < HO; yo++)
      for (int xo = 0; xo < WO; xo++) {
        int32_t acc = 0;
        for (int ky = 0; ky < KH; ky++)
          for (int kx = 0; kx < KW; kx++)
            for (int ci = 0; ci < CI; ci++) {
              acc += ifm[yo + ky][xo + kx][ci] * wgt[co][ky][kx][ci];
              st.macs++;
              st.bytes += 2 * ELEM;
            }
        ofm[yo][xo][co] = acc;
        st.bytes += ELEM;
      }
```
:::

这个层要做 7225344 次乘加。每次乘加都从主存取操作数要搬 57903104 字节，三个张量各搬一遍只要 252416 字节，两者相差 229 倍。

## 在一台标量处理器上数周期

::: {.并排 left=50%}
![](fig/machine-0.svg){width=100%}

```c
        for (int ky = 0; ky < KH; ky++)
          for (int kx = 0; kx < KW; kx++)
            for (int ci = 0; ci < CI; ci++) {
              int32_t a = ld(&ifm[yo + ky][xo + kx][ci]);
              int32_t w = ld(&wgt[co][ky][kx][ci]);
              acc = mac(acc, a, w);
              ctrl(4);
            }
        sd(&ofm[yo][xo][co], acc);
        ctrl(4);
```
:::

每条指令占一个周期，访存还要等主存 100 个周期。平均每次乘加 207.4 个周期，其中只有 1 个周期在做乘加，运算单元的利用率是 0.48%。

## 加上一级缓存

::: {.并排 left=44%}
![](fig/machine-1.svg){width=100%}

```c
static int cache(uint32_t addr, int is_write) {
  uint32_t block = addr / LINE, index = block % SETS, tag = block / SETS;
  now++;
  Line *victim = &lines[index][0];
  for (int w = 0; w < WAYS; w++) {
    Line *l = &lines[index][w];
    if (l->valid && l->tag == tag) {
      hits++;
      l->used = now;
      if (is_write) l->dirty = 1;
      return L1_LATENCY;
    }
    if (l->used < victim->used) victim = l;
  }
  misses++;
  if (victim->valid && victim->dirty) st.bytes += LINE;
  st.bytes += LINE;
  victim->valid = 1;
  victim->dirty = is_write;
  victim->tag = tag;
  victim->used = now;
  return L1_LATENCY + MEM_LATENCY;
```
:::

命中率 99.42%，每次乘加降到 16.18 个周期。但是输出通道在最外层，整张输入特征图被重读了 32 遍，片外访存仍是最少值的 27 倍。

## 把循环分块，再把访存的时间减成零

::: 上下
![](fig/cycles.svg){width=52%}

```c
void run(int argc, char **argv) {
  ideal = (argc > 1 && strcmp(argv[1], "ideal") == 0);
  for (int co0 = 0; co0 < CO; co0 += TCO)
    for (int y0 = 0; y0 < HO; y0 += TP)
      for (int x0 = 0; x0 < WO; x0 += TP)
        block(co0, y0, x0);
  flush();
}
```
:::

分块让片外访存降到八分之一，周期数却几乎没变，因为这台机器的算力太低，带宽本来就不是瓶颈。即使访存不花时间，一次乘加仍要 7 个周期。

## 搬运比计算贵得多

<!-- 大纲 专用化的维度与技术路线 -->

![](fig/energy.svg){width=72%}

专用化在四个维度上做取舍，分别是数据的位宽、一条指令覆盖的乘加次数、片上存储的组织和控制的方式。其中片上存储最关键，因为从片外读一个字的能耗是一次 8 位乘加的约五千倍。

## 四条技术路线与关键指标

![](fig/spectrum.svg){width=70%}

越专用的硬件能效越高、能支持的负载越窄，开发一次所需的时间也越长。读规格表时要注意峰值算力总是对某一种数据格式而言的，而且只有算术强度足够高的算子才达得到峰值。

## 让一条指令做更多的乘加

::: {.并排 left=56%}
![](fig/granularity.svg){width=100%}

```c
static void matrix(void) {
  for (int y0 = 0; y0 < HO; y0 += TP)
    for (int x0 = 0; x0 < WO; x0 += TP)
      for (int co0 = 0; co0 < CO; co0 += N)
        for (int ky = 0; ky < KH; ky++)
          for (int kx = 0; kx < KW; kx++)
            for (int ci0 = 0; ci0 < CI; ci0 += N) {
              wload();
              mma(y0, x0, co0, ky, kx, ci0);
              ctrl(4);
            }
}
```
:::

向量化把算力和带宽需求同时提高 16 倍，利用率与算术强度都没有改善。矩阵单元让 256 个运算单元共用 16 条输入通路，每次乘加读入的元素只剩二十四分之一。

## 用 Roofline 判断瓶颈在哪里

<!-- 大纲 Roofline 与数据流 -->

![](fig/roofline.svg){width=62%}

一个算子能达到的性能是峰值算力与算术强度乘以带宽两者中的较小值。同一个层在同一台机器上，只因为数据怎么搬不同，就落在 Roofline 的不同位置。

## 哪一个张量留在片上

::: {.并排 left=64%}
![](fig/dataflow.svg){width=100%}

```c
static void use_o(int co_t, int p_t) {
  long id = (long)co_t * NP + p_t;
  if (id == last_o) return;
  if (last_o >= 0) move(o_elems);
  if (visited[co_t][p_t]) move(o_elems);
  visited[co_t][p_t] = 1;
  last_o = id;
}
```
:::

片上只放得下每个张量的一块时，最内层循环是哪个维度就决定了哪个张量驻留。输出驻留把部分和留在片上，片外访存只有另外两种的一半。

## 深度学习处理器的结构

<!-- 大纲 深度学习处理器的结构 -->

![](fig/dlp.svg){width=76%}

从标量处理器出发，去掉分支预测器与数据缓存，换上软件显式搬运的便笺存储、代理搬运的 DMA、权重驻留的矩阵单元和做硬件循环的地址生成器，就得到一台最小可用的深度学习处理器。
