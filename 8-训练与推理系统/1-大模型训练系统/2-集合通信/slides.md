# 集合通信

## 集中到一张卡上加，它一个人经手七份数据

<!-- 大纲 从集中归约到环形归约 -->

::: 上下
![](fig/naive.svg){width=78%}

```c
    for (int r = 1; r < np; r++) {            /* 0 号进程逐个收下，收一个加一个 */
      cc_recv(tmp, k, r);
      cc_add(grad, tmp, k);
    }
    cc_step = 1;
    for (int r = 1; r < np; r++) cc_send(grad, k, r);   /* 再把结果逐个发回去 */
```
:::

八个进程、每个进程 8 MiB 时实测 14 条消息、112 MiB 流量，其中 56 MiB 进、56 MiB 出全部穿过 0 号进程，是其余进程各自经手的七倍。

## 二项树把最忙的进程降到三份

::: 上下
![](fig/tree.svg){width=80%}

```c
  for (int mask = 1; mask < np; mask <<= 1) {    /* 自底向上归约，每轮配对的距离翻倍 */
    if (rank & mask) { cc_send(grad, k, rank - mask); break; }
    if (rank + mask < np) { cc_recv(tmp, k, rank + mask); cc_add(grad, tmp, k); }
    cc_step++;
  }
```
:::

总流量仍是 112 MiB，最忙的进程却只经手 $\lceil \log_2 N \rceil = 3$ 份。代价是每轮工作的链路数实测为 4、2、1，越靠近树根带宽越闲。

## 环形的两趟让每张卡只搬 2(N−1)/N 份

::: 上下
![](fig/ring.svg){width=74%}

```c
  for (int s = 0; s < np - 1; s++) {            /* 归约散播：收到一段就把它加进自己的那一段 */
    long send_idx = (rank - s + np) % np, recv_idx = (rank - s - 1 + np) % np;
    cc_sendrecv(grad + send_idx * seg, tmp, seg, next, prev);
    cc_add(grad + recv_idx * seg, tmp, seg);
    cc_step++;
  }
```
:::

两趟各 $N-1$ 步、每步每卡只发 $K/N$，于是每卡收发 $2(N-1)K/N$，实测两进程 1.00 倍、四进程 1.50 倍、八进程 1.75 倍，与卡数几乎无关。

## 六种操作，以及它们之间的组合关系

<!-- 大纲 六种操作与代价模型 -->

::: 上下
![](fig/ops.svg){width=72%}

```c
  MPI_Reduce_scatter_block(a, c, (int)seg, MPI_DOUBLE, MPI_SUM, MPI_COMM_WORLD);
  MPI_Allgather(c, (int)seg, MPI_DOUBLE, d, (int)seg, MPI_DOUBLE, MPI_COMM_WORLD);
  MPI_Allreduce(a, b, (int)n, MPI_DOUBLE, MPI_SUM, MPI_COMM_WORLD);
  ok = 1;
  for (long i = 0; i < n; i++) if (d[i] != b[i]) ok = 0;
```
:::

六种操作的语义逐个调库核对，两个、四个、八个进程下全过；归约散播接全收集的输出与直接全归约的输出逐位相同。

## 延迟加带宽的模型给出树形与环形的交叉点

::: 上下
![](fig/cost.svg){width=66%}

```c
static double crossover(int np, double a, double b) {
  double l = ceil(log2((double)np));
  return a * (np - 1 - l) / (b * (l - (double)(np - 1) / np));
}
```
:::

小消息时延迟项主导因而树形的 $2\log_2 N$ 轮更划算，大消息时带宽项主导因而环形的 $2(N-1)K/N$ 更划算，交叉点随进程数增大。

## 两个参数在本机量出来，算法锁死再验两端

```c
  double a = ping_pong(rank, 8, 2000);                   /* 8 字节的单程时间就是 α */
  double big = ping_pong(rank, 8L << 20, 20);            /* 8 MiB 的单程时间 */
  double b = (big - a) / (double)(8L << 20);             /* 扣掉 α 之后摊到每个字节 */
```

本机 $\alpha$ 为 1.1 到 1.35 微秒、带宽 2.1 到 2.3 GB/s，交叉点算出 64 个进程时约 30 KB。把 Open MPI 的算法锁死再测，8 MiB 的全归约上环形 13.5 毫秒、递归倍增 22 毫秒，而 8 字节那一端两者都在 3 微秒上下、差别落在噪声里。

## 分层归约只让 1/g 的数据过网络

<!-- 大纲 分层归约与通信库 -->

![](fig/hier.svg){width=62%}

机内先做归约散播，每张卡只留 $1/g$ 的结果，再拿这 $1/g$ 跨机做全归约，最后机内全收集散回去。过网络的字节数降到原来的 $1/g$，多出来的那趟机内通信便宜得多。

## 通信库把一次全归约翻译成具体的收发

![](fig/libs.svg){width=86%}

库先建立连接、探测拓扑、在拓扑上搜出通信路径，最后才按消息大小选算法与协议。环怎么嵌、树怎么建由拓扑决定，选环形还是树形由消息大小决定。
