# 数据并行原语

## 按元素独立的映射

<!-- 大纲 映射、归约与扫描 -->

::: 上下
![](fig/map.svg){width=86%}

```c
static void *mapper(void *a) {
  Seg *s = a;
  pin(s->id);
  for (long i = s->lo; i < s->hi; i++) out[i] = fmap(in[i]);
  return NULL;
}
```
:::

工作量 $O(n)$、深度 $O(1)$，元素之间没有任何依赖，所以怎么划分都行、不需要同步；实测两条线程 1.99 倍、四条 2.14 倍，正是本机的上限。

## 把累加的链换成归约的树

::: 上下
![](fig/reduce.svg){width=90%}

```c
static inline float treesum(const float *a, long lo, long hi) {
  if (hi - lo == 1) return a[lo];
  long mid = lo + (hi - lo) / 2;
  return treesum(a, lo, mid) + treesum(a, mid, hi);
}
```
:::

加法次数都是 $n-1$ 次，深度从 $n-1$ 降到 $\log_2 n$。但纯树形在一条线程上反而慢 2.35 倍：深度决定的是能快到哪里，不是现在多快。

## 看起来不可并行的前缀和

::: 上下
![](fig/scan.svg){width=84%}

```c
static void scan_serial(const float *x, float *y, long m) {
  float s = 0;
  for (long i = 0; i < m; i++) { s += x[i]; y[i] = s; }
}
```
:::

第 $i$ 项只要知道它所在那一段之前全部元素的和就能在段内独立算出来，于是扫描变成一次归约加一次扫描加一次带初值的扫描，深度降到 $n/p + \log_2 p$。

## 两倍的工作量与它换来的并行

::: 上下
![](fig/cross.svg){width=78%}

```c
static float sum8(const float *x, long m) {
  float s[8] = { 0, 0, 0, 0, 0, 0, 0, 0 }, r = 0;
  long i = 0;
  for (; i + 8 <= m; i += 8)
    for (int k = 0; k < 8; k++) s[k] += x[i + k];
  for (; i < m; i++) r += x[i];
  return ((s[0] + s[1]) + (s[2] + s[3])) + ((s[4] + s[5]) + (s[6] + s[7])) + r;
}
```
:::

上行那一趟是归约，次序可以改，用八个累加器打散依赖链；下行那一趟是真正的链，改不了。四条线程在五十二万个元素处才越过 1.02。

## 聚集的代价来自下标的局部性

<!-- 大纲 聚集、散布与组合 -->

::: 上下
![](fig/gather.svg){width=84%}

```c
static void *gatherer(void *a) {
  Seg *s = a;
  pin(s->id);
  for (long i = s->lo; i < s->hi; i++) out[i] = data[idx[i]];
  return NULL;
}
```
:::

同一段代码、同一个规模，只换下标的分布：顺序 1.14 纳秒，块内随机 1.31 纳秒，完全随机 13.65 纳秒。这 12 倍全部来自访存，与深度无关。

## 散布的冲突：原子加、私有副本与分段归约

::: 上下
![](fig/scatter.svg){width=84%}

```c
  long i = s->lo;
  while (i < s->hi) {
    int32_t k = sbin[i];
    int c = 0;
    while (i < s->hi && sbin[i] == k) { c++; i++; }
    b[k] += c;
  }
```
:::

原子加 6.94 纳秒且线程越多越慢，私有副本 0.79 纳秒，下标排好序之后的分段归约 0.68 纳秒。把细粒度同步换成一次排序，在线程很多的机器上才划算。

## 用映射、扫描、散布拼出紧致化

::: 上下
![](fig/compact.svg){width=82%}

```c
  } else if (s->phase == 1) {                  /* 扫描：本段标志的排除式前缀和即输出位置 */
    long k = base[s->id];
    for (long i = s->lo; i < s->hi; i++) { pos[i] = (int32_t)k; k += flag[i]; }
  } else if (s->phase == 2) {                  /* 散布：按位置把留下的元素写出去 */
    for (long i = s->lo; i < s->hi; i++) if (flag[i]) out[pos[i]] = a[i];
```
:::

手写循环 49.0 毫秒，三趟的原语版一条线程慢 1.45 倍而四条快 1.47 倍。换来的是这段代码与划分、线程数乃至后端无关。

## 同一个扫描在 GPU 的三层上

<!-- 大纲 GPU 上的实现 -->

![](fig/gpu.svg){width=96%}

束内用工作量 $O(N\log N)$ 的朴素形式，块内用共享内存上的两趟形式，块间按全局内存读写量分档，单趟链式扫描只要约 $2n$。本机没有 GPU，这两页只按公开材料叙述。

## 基数排序里的两处前缀和

![](fig/radix.svg){width=96%}

一个元素的目标位置由键比它小的元素总数与前面同键的元素个数相加而成，两者各是一次排除式前缀和；计数排序稳定，所以从低位往高位逐趟扫描就排好了整个数值。
