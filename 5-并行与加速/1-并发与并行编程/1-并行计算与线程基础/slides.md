# 并行计算与线程基础

## 两条线程放在哪里，决定了是并发还是并行

<!-- 大纲 并发与并行 -->

::: 上下
![](fig/conc.svg){width=92%}

```c
  int same_cpu[2] = { 0, 0 }, two_cores[2] = { 0, 1 };
  double bw[3] = { 1e18, 1e18, 1e18 }, bc[3] = { 0, 0, 0 };
```
:::

两条线程挤在一个逻辑处理器上时墙上时间 0.4954 秒、处理器时间也不变，这是并发；分在两个物理核上是 0.2541 秒对 0.5075 秒，这才是并行。

## 并行的层次与弗林的四类机器

![](fig/layers.svg){width=96%}

指令级、数据级、任务级与请求级并行是叠加的，越往上要程序员自己写的越多。弗林 1966 年按指令流与数据流各有几条把机器分成四类，本小节的多核机器属于 MIMD，写法上通常是 SPMD。

## 切成两半：创建、各算一半、汇合

<!-- 大纲 加速比为什么拿不满 -->

::: {.并排 left=52%}
![](fig/split.svg){width=100%}

```c
static void *half(void *a) {
  Job *j = a;
  if (j->cpu >= 0) pin(j->cpu);
  j->out = hits(j->lo, j->hi);
  return NULL;
}
```
:::

实测加速比 1.95，效率 98%。差掉的 2% 不是创建线程的钱，按 4.1.6 的每条线程 41.5 微秒算，两条只占那半秒的万分之二；它来自汇合点，先完的那条要空等后完的那条。

## 粒度小到和创建开销同一量级就不值得切

```c
  double t0 = now();
  pthread_create(&th[0], NULL, half, &job[0]);
  pthread_create(&th[1], NULL, half, &job[1]);
  pthread_join(th[0], NULL);
  pthread_join(th[1], NULL);
```

一百万个样本时加速比 1.83，二十万个时 1.61，十万个时 1.40，五万个时 1.06，两万个时只有 0.68：串行 92 微秒，两条线程反而 136 微秒。差额稳定在一百微秒上下。

## 用 std::thread 写同一件事

```cpp
static void chunk(long lo, long hi, long &out) { out = hits(lo, hi); }
```

```cpp
    for (int i = 0; i < p; i++)
      th.emplace_back(chunk, NBASE * i / p, NBASE * (i + 1) / p, std::ref(part[i]));
    for (std::thread &x : th) x.join();
```

参数不必挤进一个 `void *`，但都是按值复制到新线程手里的，要改调用者的变量必须用 `std::ref` 包一层；线程对象只能移动不能复制；析构时还可汇合，标准库直接调用 `std::terminate`。实测同样是 1.96 到 1.99 倍。

## 加速比与效率：拐点落在两条线程

::: {.并排 left=58%}
![](fig/scale.svg){width=100%}

```c
  for (int r = 0; r < ROUNDS; r++)
    for (int p = 1; p <= pmax; p++) {
      double t = run(p, bind, &sum);
      if (t < best[p]) best[p] = t;
    }
```
:::

一到二快了 1.94 倍，二到四只快 1.06 倍，因为四个逻辑处理器只坐落在两个物理核上。把两条线程绑在一对同胞上实测只有 1.07 倍，绑在两个物理核上是 1.95 倍。

## 串行段吃掉多少：与阿姆达尔对照

::: {.并排 left=52%}
![](fig/amdahl.svg){width=100%}

```c
        long ser = (long)(fs[k] * (double)NBASE), par = NBASE - ser;
        double a = timed(ser, par, 0, &h1), b = timed(ser, par, p, &hp);
        if (a < b1[k]) b1[k] = a;
        if (b < bp[k]) bp[k] = b;
```
:::

阿姆达尔 1967 年的原文里没有公式。实测点落在代入 2.08 的那条线上而不是代入 $P=4$ 的那条，因为式子里的 $P$ 本意是并行段真快了多少倍。

## 让问题随处理器一起长大

::: 上下
![](fig/weak.svg){width=84%}

```c
        long par = par0 * p;
        double a = timed(ser, par, 0, &h1);
        double b = timed(ser, par, p, &hp);
```
:::

串行段占一半时，固定规模下四条线程只有 1.36 倍，放大规模下是 1.70 倍；两条线程那一组问题大了一半，运行时间只从 0.4996 秒涨到 0.5042 秒。

## 伪共享：两个计数器挨得太近

<!-- 大纲 共享的代价与线程的可见性 -->

::: 上下
![](fig/false.svg){width=78%}

```c
  volatile long *p = g->p;
  for (long i = 0; i < iters; i++) (*p)++;
```
:::

一致性的单位是缓存行而不是变量。同一行内每次自增 3.1 纳秒，分到两行 2.1 纳秒；原子读改写则是三十纳秒对 7 纳秒。

## 部分和放在哪里，决定能不能并行

```c
static void *tally_local(void *a) {
  Arg *g = a;
  pin(g->cpu);
  long c = 0;
  for (long j = g->lo; j < g->hi; j++) {
    double x = (double)(mix(2 * (uint64_t)j) >> 11) * 0x1p-53;
    double y = (double)(mix(2 * (uint64_t)j + 1) >> 11) * 0x1p-53;
    if (x * x + y * y < 1.0) c++;
  }
  *(long *)g->p = c;
  return NULL;
}
```

累加在自己栈上的局部变量里，加速比 1.96；每命中一次就更新一次共享数组的元素，即便相隔一个缓存行也只剩 1.00；把两个元素挪到挨着，变成 0.70，两条线程比一条还慢。

## 线程共享什么、各自独有什么

```c
static void *probe(void *a) {
  int id = (int)(long)a;
  long local = id;
  tvar += id;
  gvar += id;
  rec[id] = (Rec){ id, (long)&local, (long)&gvar, (long)heap, (long)&tvar,
                   (long)__builtin_thread_pointer(), tvar };
  return NULL;
}
```

四条线程看到的 `&gvar` 与堆地址相同，`gvar` 最后是 106；栈上变量的地址两两相差 8392704 字节，即 8 MiB 栈加一个保护页。`_Thread_local` 的那一份各不相同，而它与线程指针的距离是同一个常数 $-8$，可见由 `%fs` 加固定偏移寻址。

## 把编号告诉线程：一种错法与三种正确做法

::: 上下
![](fig/pass.svg){width=92%}

```c
    for (int i = 0; i < NT; i++) pthread_create(&th[i], NULL, show, &i);
    for (int i = 0; i < NT; i++) pthread_join(th[i], &got[i]);
```
:::

传循环变量的地址时四条线程读到的全是 4。正确的做法是传值、传一块只属于它的内存，或者传调用者栈上活到汇合之后的数组元素。

## 共享内存与消息传递

<!-- 大纲 并行机器与编程模型 -->

![](fig/models.svg){width=92%}

几个核共用一个地址空间时通信就是读写同一个地址；各节点只看得见自己的内存时通信要写成成对的发送与接收。两者只决定通信的代价，不决定能写出什么程序，不相符的那一种要用软件补上硬件没做的事。

## 数据并行与任务并行

| | 数据并行 | 任务并行 |
| --- | --- | --- |
| 做法 | 许多执行单元对不同的数据做同样的操作 | 各条执行流做不同的事 |
| 并行度 | 随问题规模一起长 | 由任务的条数决定 |
| 适合 | 规整的大批量计算 | 依赖关系复杂、形态各异的工作 |
| 往下看 | GPU 的数据并行见 7.1.2 | 任务划分与调度见 5.1.7 |

本小节的蒙特卡洛积分是数据并行。两者常常叠在一起用，一个任务并行的流水线里每一级内部又是数据并行的。
