# 并行程序设计与任务调度

## 各段耗时相差八十倍的一个积分

<!-- 大纲 负载不均与静态划分 -->

::: 上下
![](fig/load.svg){width=78%}

```c
static inline double f(double x) {
  long i = (long)x;
  double u = x - (double)i, s = 0;
  int k = spikes(i);
  for (int j = 0; j < k; j++) {
    double d = u - ((double)j + 0.5) / k;
    s += WIDTH / (d * d + WIDTH * WIDTH);
  }
  return s;
}
```
:::

一个单元里的尖峰个数由 `spikes` 按段给出。尖峰越密，被积函数越贵，自适应积分要细分的层数也越多，两者叠加之后 8 个段的耗时相差 81.7 倍。

## 静态划分：最慢的那条线程决定全局

::: 上下
![](fig/imbal.svg){width=76%}

```c
  for (long i = p->lo; i < p->hi; i++) r[i] = cell(i);
```
:::

单元平均分给两条线程，一条忙了 276 毫秒而另一条只忙了 87 毫秒，加速比 1.31，离本机的 1.95 差得很远。

## 细分任务，放进一个共享队列

<!-- 大纲 动态分配与工作窃取 -->

::: 上下
![](fig/queue.svg){width=84%}

```c
  for (;;) {
    long k = atomic_fetch_add(&next_task, 1);
    if (k >= ntask) break;
    h->got++;
    long lo = (long)NCELL * k / ntask, hi = (long)NCELL * (k + 1) / ntask;
    for (long i = lo; i < hi; i++) r[i] = cell(i);
  }
```
:::

任务数一旦远多于线程数，先做完的线程就把剩下的活接了过去：忙闲不均系数从 1.52 降到 1.00，加速比从 1.31 升到 1.98。

## 取一次任务的代价随争用上升

::: {.并排 left=58%}
![](fig/cost.svg){width=100%}

```c
#define POPS 1000000L
static _Atomic long pop_ctr;
static void *popper(void *a) {
  pin(*(int *)a);
  for (long k = 0; k < POPS; k++) atomic_fetch_add(&pop_ctr, 1);
  return NULL;
}
```
:::

把任务体掏空只留领号，开销就量得出来：共享计数器从 10.3 纳秒涨到 86.6，私有队列几乎不涨。

## 每条线程一个双端队列，没活了去偷

::: 上下
![](fig/steal.svg){width=82%}

```c
static int steal_head(Deque *d, Task *out) {
  int ok = 0;
  lock(d);
  if (d->tail > d->head) { *out = d->q[d->head++]; ok = 1; }
  unlock(d);
  return ok;
}
```
:::

主人在队尾推入取出，小偷在队头取出，两端平时谁也碰不到谁。512 个任务只偷了 93 次，这个数就是负载不均的度量。

## 派生右半、自己做左半，汇合时边等边干

<!-- 大纲 派生汇合与粒度 -->

::: 上下
![](fig/forkjoin.svg){width=80%}

```c
static double join(Spawn *s, Worker *w) {
  if (pop_if(w, s)) execute(s, w);
  else while (!atomic_load(&s->done)) help(w);
  return s->res;
}
```
:::

递归分治事先不知道会有多少任务，于是在每个节点上派生一半、自己做另一半；汇合点不空等，而是去偷别人的活干。

## 粒度扫出的那条 U 形曲线

![](fig/grain.svg){width=78%}

左端 1.31 坏在负载不均，右端 1.68 坏在每次派生加汇合的那 50 纳秒，最优的一档在一个任务 89 微秒上下。

## 工作量与深度给出的上界

<!-- 大纲 工作量与深度 -->

::: 上下
![](fig/span.svg){width=84%}

```c
static double node(double x) {
  for (int i = 0; i < SPIN; i++) x = x * 0.9999999 + 1e-9;
  return x;
}
```
:::

加速比的上限是 $\min\{P,\ W/D\}$，只有一条链时两条线程一点也快不了；六档实测全部落在 $\max\{W/P, D\}$ 与 $W/P + D$ 之间。

## 分解、分配、编排、映射

<!-- 大纲 设计方法 -->

![](fig/design.svg){width=86%}

本小节从头到尾没有动过分解和编排，三次改动全在分配上，外加映射上的绑核这一笔；分配和映射是纯粹的调度问题，可以交给框架。
