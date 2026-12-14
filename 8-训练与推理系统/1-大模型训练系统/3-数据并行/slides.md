# 数据并行

## 把一个批次切给几个进程，再把梯度加起来

<!-- 大纲 从切分批次到通信与计算的比 -->

::: 上下
![](fig/split.svg){width=58%}

```c
    net_feed(m, (long)s * gbs + (long)rank * m->b);
    net_zero(m);
    double ls = net_step(m, NULL, NULL), tot = 0.0;
```
:::

全局批量固定为 64 时，单进程每步 257.5 毫秒、两个进程 150.1 毫秒、四个进程 162.0 毫秒，加速比的上限由两个物理核定，见 5.1.1。

## 归约出来的梯度与单进程算的逐位相同

::: 上下
![](fig/same.svg){width=54%}

```c
    for (int r = 1; r < np; r++) {
      MPI_Recv(tmp, (int)m.n, MPI_DOUBLE, r, 1, MPI_COMM_WORLD, MPI_STATUS_IGNORE);
      for (long i = 0; i < m.n; i++) ord[i] += tmp[i];
    }
```

:::

按进程号从小到大归约与单进程逐块相加的结果一个元素不差，调库的全归约只差一两个最低位，最大相对差 $1.8\times10^{-16}$。

## 通信与计算的比只由每进程的样本数说了算

::: 上下
![](fig/ratio.svg){width=46%}

```c
static double ring_ms(int np, long bytes, double a, double beta) {
  if (np < 2) return 0.0;
  return (2.0 * (np - 1) * a + 2.0 * (np - 1) / np * (double)bytes * beta) * 1e3;
}
```
:::

要搬的字节数只由参数量决定，运算次数正比于每进程的样本数，两者之比 $c/(6b)$ 里参数量约掉了，令其相等得 $b^* = (c/3)(F/B)$。

## 按参数的相反次序装桶，一桶就绪就能发

<!-- 大纲 分桶与把通信藏起来 -->

```c
static inline int net_buckets(const Net *m, long cap, long *bs, long *bn, int *last) {
  int nb = 0;
  long i = m->nt - 1;
  while (i >= 0) {
    long hi = m->off[i] + m->len[i], tot = 0;
    while (i >= 0 && (tot == 0 || (tot + m->len[i]) * (long)sizeof(double) <= cap)) {
      tot += m->len[i]; i--;
    }
    bs[nb] = hi - tot; bn[nb] = tot; last[nb] = (int)(i + 1); nb++;
  }
  return nb;
}
```

反向传播按参数的相反次序产生梯度，所以桶也按这个次序装，一桶里编号最小的张量一到齐整桶就齐。本机的网络有 128 个张量，32 KiB 的桶容量装出 128 个桶，4 MiB 装出 3 个。

## 算完一桶就发一桶，通信藏进反向传播

::: 上下
![](fig/overlap.svg){width=62%}

```c
  } else if (h->mode == 4 && h->next < h->nb && t == h->last[h->next]) {
    MPI_Iallreduce(MPI_IN_PLACE, m->g + h->start[h->next], (int)h->cnt[h->next],
                   MPI_DOUBLE, MPI_SUM, MPI_COMM_WORLD, &h->req[h->nreq++]);
    h->next++;
    h->calls++;
    hk_progress(h);
  }
```
:::

同样的字节数、同一套非阻塞接口，等反向结束再发时每步 22.02 毫秒、收尾等 7.95 毫秒，装满一桶就发只要 16.53 毫秒、收尾只剩 0.12 毫秒。

## 桶太大藏不住，桶太小延迟吃不消

![](fig/bucket.svg){width=84%}

藏不住的部分约为 $2B(N-1)\alpha + \frac{2(N-1)}{N}\frac{K}{B}\beta$，最优桶数是 $B^* = \sqrt{K\beta/(N\alpha)}$。本机 $\alpha$ 只有 1.2 微秒，所以两个进程时最优 40 个桶，128 个进程时只剩 5 个。

## 梯度累积把每个优化器步骤的同步压到一次

```c
      net_zero(&m);                           /* 累积期间不清零，梯度自然相加 */
      double ls = 0.0;
      for (int u = 0; u < acc[k]; u++) {
        net_feed(&m, (long)s * gbs + (long)u * np * mbs[k] + (long)rank * mbs[k]);
        ls += net_step(&m, NULL, NULL);
      }
      MPI_Allreduce(MPI_IN_PLACE, m.g, (int)m.n, MPI_DOUBLE, MPI_SUM, MPI_COMM_WORLD);
      calls++;                                /* 一个优化器步骤只同步这一次 */
      net_update(&m, gbs, 0.02);
```

全局批量等于微批量、累积步数与数据并行度之积。微批 8 不累积、微批 4 累积两步、微批 2 累积四步，六步之后损失一致到小数点后十二位，而集合通信从 4 次、2 次压到 1 次。各进程的样本由 `DistributedSampler` 按同一个种子打乱后隔行取走，互不重叠。

## 参数服务器的流量全压在中心节点上

<!-- 大纲 参数服务器、大批次与梯度压缩 -->

![](fig/ps.svg){width=82%}

中心节点一步经手 $2NK$ 字节而每个工作节点只经手 $2K$，节点一多它先到顶；全归约每个进程只经手 $2(N-1)K/N$，与进程数几乎无关。异步与有界陈旧用参数的新鲜度换吞吐。

## 换更短的格式发梯度，字节减半而误差涨五个数量级

```c
/* bf16 就是把 float 的低 16 位尾数去掉，这里按就近舍入到偶数做取整 */
static uint16_t f2bf(float x) {
  uint32_t u;
  memcpy(&u, &x, sizeof u);
  u += 0x7FFFu + ((u >> 16) & 1u);
  return (uint16_t)(u >> 16);
}
```

同一份梯度按双精度、单精度、bf16 发出去，字节数是 8.06、4.03、2.02 MiB，最大相对误差是 0、$4.3\times10^{-8}$、$3.8\times10^{-3}$。量化与稀疏化再往下压，靠误差反馈把丢掉的留在本地补回来。
