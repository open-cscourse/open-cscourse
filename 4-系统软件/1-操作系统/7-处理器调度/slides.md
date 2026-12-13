# 处理器调度

## 周转、响应与公平是三个不同的指标

<!-- 大纲 经典调度算法 -->

![](fig/metric.svg){width=62%}

周转时间从到达算到做完，响应时间从到达算到第一次跑上处理器，而每一次从就绪到被选中的间隔是调度延迟。这几个量不能同时最优，切换开销还要单独记一笔账。

## 一个长任务排在前面，短任务全得陪着等

::: 上下
![](fig/convoy.svg){width=66%}

```c
/* 先来先服务：就绪集合里排队排得最久的那个，一直跑到它自己停下来 */
static int pick_fcfs(void) {
  int best = -1;
  for (int i = 0; i < NT; i++)
    if (is_ready(i) && (best < 0 || T[i].ready_at < T[best].ready_at)) best = i;
  return best;
}
```
:::

实测先来先服务的平均等待是 70 毫秒，换成短作业优先是 10 毫秒。总忙碌时间一分一秒没变，变的只是顺序。

## 先跑短的要能抢占，代价是长任务被饿死

```c
/* 最短剩余时间优先比的是还剩多少活，短作业优先比的是总长度。两者都要求预先知道运行长度 */
static long key_short(int i) { return eq("sjf") ? total(i) : remain(i); }

static int pick_srtf(void) {
  int best = -1;
  for (int i = 0; i < NT; i++)
    if (is_ready(i) && (best < 0 || key_short(i) < key_short(best))) best = i;
  return best;
}
```

十六个任务的负载上实测，非抢占的短作业优先把平均周转时间从 205.15 毫秒只降到 198.32 毫秒，允许抢占之后降到 96.06 毫秒；而最坏一次等待从时间片轮转的 44.04 毫秒涨到 406.65 毫秒。

## 时间片的两头：调度延迟与切换开销

![](fig/quantum.svg){width=42%}

四个等长任务时最坏一次等待恰好是 $(n-1)q$，实测时间片 0.5 毫秒时 1.51 毫秒、50 毫秒时 150.01 毫秒；按一次切换 1.6 微秒算，切换开销占比同时从 0.32% 降到 0.003%。

## 不知道长度，就先当短作业放进最高级

::: {.并排 left=45%}
![](fig/mlfq.svg){width=92%}

```c
static int pick_mlfq(void) {
  if (BOOST && now >= boost_at) {
    for (int i = 0; i < NT; i++) { T[i].level = 0; T[i].q_used = 0; }
    boost_at = now + BOOST;
  }
  int best = -1;
  for (int i = 0; i < NT; i++) {
    if (!is_ready(i)) continue;
    if (best < 0 || T[i].level < T[best].level ||
        (T[i].level == T[best].level && T[i].ready_at < T[best].ready_at)) best = i;
  }
  return best;
}
```
:::

实测交互型任务的调度延迟从 3.780 毫秒降到 0.897 毫秒，已逼近预知长度的 0.809 毫秒；代价是会被钻空子。

## 按权重分，而不是按优先级排队

<!-- 大纲 公平份额调度与 Linux 调度器 -->

::: 上下
![](fig/share.svg){width=58%}

```c
    T[i].q_used += ran;
    while (T[i].q_used >= QUANTUM) { T[i].q_used -= QUANTUM; T[i].pass += BIG / T[i].weight; }
```
:::

权重 1:2:4:8 的四个任务在一秒的窗口里，步幅调度分到 68.0、136.0、267.7、528.0 毫秒，理想值是 66.7、133.3、266.7、533.3。

## 有资格的任务里挑虚拟截止时间最早的

::: 上下
![](fig/vrt.svg){width=58%}

```c
static int pick_eevdf(void) {
  long V = avg_vrt();
  int best = -1;
  for (int i = 0; i < NT; i++) {
    if (!is_ready(i) || T[i].vrt > V) continue;
    if (best < 0 || T[i].vdl < T[best].vdl) best = i;
  }
  return best < 0 ? pick_vrt() : best;
}
```
:::

资格判据管公平，虚拟截止时间管延迟。实测交互型任务的调度延迟降到 0.513 毫秒，比多级反馈队列还低。

## 本机内核是 EEVDF，nice 每一级差 1.25 倍

![](fig/nice.svg){width=40%}

CFS 自 6.6 起已由 EEVDF 取代，本机内核是 6.12.117。实测从 `/proc/<pid>/sched` 读出的权重与 `sched_prio_to_weight` 逐项相符，而基础时间片实测 3.74 到 3.99 毫秒，不随任务数变化。

## 单调速率排不下的，最早截止时间优先排得下

<!-- 大纲 实时调度与优先级反转 -->

![](fig/rms.svg){width=72%}

三个周期任务 $(5,2)$、$(7,2)$、$(11,3)$ 毫秒的利用率是 0.958，超过单调速率的判据 $3(2^{1/3}-1)=0.780$ 而不超过 1。模拟 167 个作业，实测单调速率错过 4 次截止时间，最早截止时间优先一次也不错过。

## 高优先级任务被一个不相干的任务挡住

::: {.并排 left=45%}
![](fig/inv.svg){width=86%}

```c
static void *holder(void *a) {
  (void)a; setprio(1); pin();
  pthread_mutex_lock(&lk);
  t_acq = wall(); holder_in = 1;
  work(0.20);
  holder_prio = my_sched("prio");
  t_rel = wall();
  pthread_mutex_unlock(&lk);
  return NULL;
}
```
:::

临界区只要算 0.2 秒，实测高优先级线程却被挡住 1.000 秒；打开优先级继承之后降到 0.200 秒。

## 搬一个任务到另一个核上要付两笔钱

<!-- 大纲 多处理器调度与资源管理 -->

![](fig/mp.svg){width=76%}

换核这个动作本身实测 13.5 微秒，是一次上下文切换的八倍；搬过去之后第一圈走完 16 KiB 工作集的访存时间从 1.64 纳秒涨到 4.7 纳秒。份额还要记在任务组上：实测配额为 20% 的控制组里，自旋进程三秒只拿到 0.620 秒。
