# 高性能缓存与预取

## 给模拟器加上时间

<!-- 大纲 缺失代价与缓存带宽 -->

::: {.并排 left=54%}
![](fig/timeline.svg){width=100%}

```c
void cache_access(const Access *a) {
  accesses++;
  uint64_t issue = next_issue;
  if (a->dep && issue < last_done) issue = last_done;
  uint64_t done = issue + access_level(0, a->addr, a->is_write, 1);
  last_done = done;
  next_issue = issue + gap;
  if (next_issue < done) next_issue = done;
}
```
:::

访存记录的每一项还带有核的编号、发出它的指令的地址 PC，以及地址是否依赖上一次访存。阻塞缓存让处理器等每次访存完成。

## 非阻塞缓存与 MSHR

::: {.并排 left=50%}
![](fig/mshr.svg){width=100%}

```c
static Mshr *pending(uint32_t block) {
  for (int i = 0; i < nmshr; i++)
    if (mshr[i].done > cycle && mshr[i].block == block) return &mshr[i];
  return NULL;
}
```

```c
      Mshr *m = lvl == 0 && nmshr ? pending(block) : NULL;
      if (m) {
        merged++;
        int wait = (int)(m->done - cycle);
        return wait > c->hit_time ? wait : c->hit_time;
      }
```
:::

MSHR 记录每次尚未完成的缺失，同一个块的后续访问并入已有的项，只有主缺失才向下一级发请求。处理器的窗口为 32 次访存时，MSHR 多于 4 个就不再有帮助。

## 关键字优先与提前重启

![](fig/cwf.svg){width=72%}

处理器只需要块里的一个字时，不必等整块到齐。提前重启在需要的字一到就继续执行，关键字优先让下一级先传这个字，再回绕传其余的字。

## 受害者缓存

::: {.并排 left=50%}
![](fig/victim.svg){width=100%}

```c
  if (lvl == 0 && nvictim) {
    for (int i = 0; i < nvictim; i++) {
      Line *v = &victim_lines[i];
      if (v->valid && v->tag == block) {
        victim_hits++;
        Line old = *victim;
        *victim = *v;
        victim->tag = tag;
        victim->dirty |= is_write;
        victim->used = now;
        *v = old;
        v->tag = old.tag * c->sets + index;
        v->used = now;
        return c->hit_time + VICTIM_TIME;
      }
    }
  }
```
:::

L1 换出的块先进入一个很小的全相联缓冲，L1 缺失时先查它，命中则对调。4 项的受害者缓存就让直接映射 L1 的总周期数与 4 路组相联的相差不到 2%。

## 多体与流水化的缓存

![](fig/banks.svg){width=76%}

多体缓存按块号的低位把缓存分成几个独立的体，落在不同体的访问可以同一个周期完成。流水化缓存把命中过程分成几级，每个周期开始一次新的访问。

## 多核共享的末级缓存

<!-- 大纲 共享缓存与便笺存储 -->

::: {.并排 left=50%}
![](fig/shared.svg){width=100%}

```c
typedef struct {
  Cache l1;
  Line l1_lines[512], victim_lines[VICTIM_MAX];
  Mshr mshr[MSHR_MAX];
  uint64_t next_issue, last_done, finish;
  uint64_t window[WINDOW_MAX];
  int wpos;
  long accesses, merged, victim_hits;
  long llc_hits, llc_misses;
} Core;
```
:::

每个核有私有的状态和自己的时钟。核 1 只扫一遍大数组，却把核 0 要反复使用的块挤出去，核 0 的末级缓存命中率从 87.5% 降到 0。

## 按路划分

::: {.并排 left=52%}
![](fig/partition.svg){width=100%}

```c
static void way_range(int lvl, const Cache *c, int *lo, int *hi) {
  *lo = 0; *hi = c->ways;
  if (lvl == 1 && llc_split) {
    if (cur == &core[0]) *hi = llc_split;
    else *lo = llc_split;
  }
}
```

```c
  int lo, hi;
  way_range(lvl, c, &lo, &hi);
  Line *victim = &set[lo];
```
:::

每个核只能替换分给它的那几路，命中则可以发生在任何一路。核 0 分到 6 路之后，命中率恢复到 87.5%，总周期数回到单独运行时的水平。

## 便笺存储

::: {.并排 left=50%}
![](fig/spm.svg){width=100%}

```c
  int latency;
  if (a->addr - SPM_BASE < SPM_SIZE) {
    cur->spm_accesses++;
    latency = SPM_TIME;
  } else {
    latency = access_level(0, a->addr, a->is_write, 1);
  }
```
:::

便笺存储是地址空间里的一段片上存储器，访问不查标记、不会缺失，数据由程序自己搬运。它的缺失只来自搬运，与矩阵大小无关。

## 预取的三个指标

<!-- 大纲 预取的指标与预取器 -->

![](fig/metrics.svg){width=56%}

覆盖率是被消除的缺失占没有预取时全部缺失的比例，准确率是被用到的预取占发出的预取的比例，及时性是被用到的预取中数据先于需求访问到达的比例。

## 下一行预取

::: {.并排 left=52%}
![](fig/nextline.svg){width=100%}

```c
static void train(const Access *a) {
  uint32_t block = a->addr >> BLOCK_BITS;
  if (pf_kind == 1 && trigger)
    for (int k = 1; k <= pf_degree; k++)
      prefetch((block + k) << BLOCK_BITS);
}
```

```c
    long useful = c->pf_useful, issued = c->pf_issued, late = c->pf_late;
    long misses = c->l1.misses;
    double coverage = useful + misses ? (double)useful / (useful + misses) : 0;
    double accuracy = issued ? (double)useful / issued : 0;
    double timeliness = useful ? 1 - (double)late / useful : 0;
```
:::

缺失以及第一次用到预取来的块时，预取后面的几个块。按行遍历时覆盖率和准确率都接近 100%，预取度要达到 16，及时性才从 0 升到 99.94%。

## 以 PC 索引的步长预取

::: {.并排 left=54%}
![](fig/stride.svg){width=100%}

```c
  if (pf_kind == 2) {
    StrideEntry *t = &cur->stride_table[(a->pc >> 2) % 16];
    if (!t->valid || t->pc != a->pc) {
      *t = (StrideEntry){ .valid = 1, .pc = a->pc, .last = a->addr };
      return;
    }
    int32_t stride = (int32_t)(a->addr - t->last);
    t->confirmed = stride == t->stride;
    t->stride = stride;
    t->last = a->addr;
    if (t->confirmed && stride != 0)
      for (int k = 1; k <= pf_degree; k++)
        prefetch(a->addr + (uint32_t)(k * stride));
  }
```
:::

每条访存指令一个表项，同一条指令的两次地址之差重复出现，就按这个步长预取。朴素矩阵乘法里步长预取的覆盖率是 96.9%，下一行预取只有 2.8%。

## 流预取

::: {.并排 left=54%}
![](fig/stream.svg){width=100%}

```c
static int stream_take(Stream *s) {
  int wait = s->ready[0] > cycle ? (int)(s->ready[0] - cycle) : 0;
  cur->pf_useful++;
  if (wait) cur->pf_late++;
  for (int i = 0; i + 1 < pf_degree; i++)
    s->ready[i] = s->ready[i + 1];
  s->ready[pf_degree - 1] = fetch_block(s->head + pf_degree);
  s->head++;
  s->used = now;
  return cur->l1.hit_time + 1 + wait;
}
```

```c
  if (pf_kind == 3 && trigger) {
    int sequential = 0;
    for (int i = 0; i < RECENT && i < cur->nrecent; i++)
      if (cur->recent[i] == block - 1) sequential = 1;
    cur->recent[cur->nrecent++ % RECENT] = block;
    if (sequential) {
      Stream *s = &cur->streams[0];
      for (int i = 1; i < STREAMS; i++)
        if (cur->streams[i].used < s->used) s = &cur->streams[i];
      s->valid = 1;
      s->head = block + 1;
      s->used = now;
      for (int i = 0; i < pf_degree; i++)
        s->ready[i] = fetch_block(block + 1 + i);
    }
  }
```
:::

连续两次缺失在相邻的块上，才分配流缓冲，预取的块放在缓冲里，不污染 L1。随机的指针追逐里，下一行预取发出了 317092 次几乎都没用的预取，流预取只发出 48 次。

## 预取的控制

<!-- 大纲 预取的控制 -->

![](fig/control.svg){width=80%}

预取的激进程度同时影响覆盖率、准确率、及时性和带宽。反馈式预取用计数器统计准确率和迟到的预取数，周期性地调整预取度。
