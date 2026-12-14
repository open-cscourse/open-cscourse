# 并行算法案例

## 四类算法的依赖结构

<!-- 大纲 依赖结构决定并行度 -->

![](fig/cases.svg){width=78%}

对每个案例都先问同一个问题：工作量与深度各是多少，障碍落在哪里。四种结构对应四种瓶颈。

## 归并排序：两半派生出去，归并留在关键路径上

<!-- 大纲 并行排序 -->

::: 上下
![](fig/msort.svg){width=88%}

```c
    Spawn s = { .lo = mid, .hi = hi, .aux = &arg, .done = 0 };
    fj_push(w, &s);
    pmsort(b, a, lo, mid, w);
    fj_join(&s, w);
  }
  merge(b, lo, mid, hi, a);
```
:::

两条线程 1.90 倍，六个数量级的粒度上几乎是一条平线。可是归并链实测 44.5 毫秒，与线程数无关，$W/D$ 只有 10.2。

## 采样排序：先定桶边界，各桶彻底独立

::: 上下
![](fig/sample.svg){width=86%}

```c
  } else if (s->phase == 1) {
    long p[MAXB];
    memcpy(p, wpos[s->id], sizeof p);
    for (long i = lo; i < hi; i++) out[p[bucket_of(inp[i])]++] = inp[i];
```
:::

每桶取 1 个样本时最大的桶是平均桶的 3.17 倍，取 256 个降到 1.11 倍；偏斜输入上按值域等分，32 个桶里只有一个非空。

## 桶数这个旋钮：深度降了，工作量多了

![](fig/depth.svg){width=84%}

桶数从 2 加到 128，深度降了 72 倍而两条线程上的总时间涨了 44%。深度要用两遍额外的扫描去换，这笔买卖在两个核上亏、在几十个核上赚。

## 压缩行存储：一次乘加要读八个字节

<!-- 大纲 稀疏矩阵向量乘 -->

::: 上下
![](fig/spmv.svg){width=86%}

```c
static float row_dot(long r) {
  float s = 0;
  for (long k = rowstart[r]; k < rowstart[r + 1]; k++) s += val[k] * x[col[k]];
  return s;
}
```
:::

算术强度 0.25 次浮点运算每字节，本机的带宽上限 21.1 GB/s 把这个算子钉在 5.3 GFLOP/s 上。四个累加器把长行的累加链打散，1.44 纳秒降到 0.96 纳秒。

## 按行平均分还是按非零元平均分

::: 上下
![](fig/split.svg){width=84%}

```c
    long want = nnz * i / p, a = 0, b = NROW;
    while (a < b) {
      long m = (a + b) / 2;
      if (rowstart[m] < want) a = m + 1; else b = m;
    }
    lo_row[i] = a;
```
:::

幂律矩阵上按行平均分，四条线程里最忙的那条扛了平均的三倍，加速比 1.22；在行起点数组上二分之后升到 2.51。

## 五点模板：轮内无依赖，轮间全是依赖

<!-- 大纲 模板计算 -->

::: 上下
![](fig/stencil.svg){width=62%}

```c
  long lo = 1 + (N - 2) * s->id / nthr, hi = 1 + (N - 2) * (s->id + 1) / nthr;
  for (long i = lo; i < hi; i++)
    for (long j = 1; j < N - 1; j++) gb[i * N + j] = five(ga, i, j, N);
```
:::

128 MiB 的网格每轮都要从内存里过一遍：两条线程 1.56 倍，四条线程还是 1.56 倍，卡在带宽上。

## 梯形分块把访存换成缓存命中

::: 上下
![](fig/block.svg){width=80%}

```c
    long p0 = i0 - (RR - r - 1), p1 = ih + (RR - r - 1);
    long q0 = j0 - (RR - r - 1), q1 = jh + (RR - r - 1);
```
:::

一块连同外面 16 圈拷进局部缓冲区连做 16 轮，多算 19.5% 的格点。一条线程慢 18%，两条线程却拿到 2.04 倍，绝对时间反超 11%。

## 波前、前沿与不加锁的更新

<!-- 大纲 其余三类案例 -->

![](fig/wave.svg){width=92%}

动态规划的反对角线上互不依赖，深度 $\Theta(n+m)$；图计算按前沿推进，度数分布造成的不均靠窃取治；随机梯度下降每步只改几个分量，所以容忍不加锁的更新。
