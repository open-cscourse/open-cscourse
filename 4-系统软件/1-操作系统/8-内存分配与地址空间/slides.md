# 内存分配与地址空间

## 空闲总量够，却没有一块装得下

<!-- 大纲 连续分配与分段 -->

::: 上下
![](fig/frag.svg){width=58%}

```c
static int choose(long size, char policy) {
  int pick = -1;
  for (int i = 0; i < nhole; i++) {
    if (hole[i].size < size) continue;
    if (policy == 'f') return i;
    if (pick < 0) pick = i;
    else if (policy == 'b' ? hole[i].size < hole[pick].size
                           : hole[i].size > hole[pick].size)
      pick = i;
  }
  return pick;
}
```
:::

程序必须整块连续地装入时，首次适配的平均利用率只有 78.6%，两千个刻度里有 1566 个卡在外部碎片上。

## 三种适配差得不多，紧凑化搬得太多

![](fig/fit.svg){width=82%}

最佳适配只比首次适配好两个百分点，最坏适配更差。一出现碎片就紧凑化能把利用率推到 93.8%，代价是搬运 250493952 个字节，相当于把整块内存抄了 239 遍。

## 分段给每段一对基址与界限

::: {.并排 left=46%}
![](fig/seg.svg){width=100%}

```c
static long translate(const Seg *tab, unsigned long laddr, int want, const char **err) {
  int s = (int)(laddr >> 28);
  long off = (long)(laddr & 0x0fffffff);
  *err = NULL;
  if (s >= NSEG) { *err = "段号越界"; return -1; }
  if (off >= tab[s].limit) { *err = "段内偏移越界"; return -1; }
  if ((tab[s].perm & want) != want) { *err = "权限不足"; return -1; }
  return tab[s].base + off;
}
```
:::

七次访问里四次翻译成物理地址，三次被界限或权限挡住；换一套基址同一个逻辑地址落到别处，而两个进程的代码段共用一份物理内存。

## 装入单位定长，外部碎片归零

![](fig/grain.svg){width=80%}

同一条任务流上，整块装入的利用率 78.6%，分成四段 83.3%，切成 4096 字节的定长页 93.7%，而因外部碎片装不进去的次数从 1566 降到 0，换来的内部碎片只有 1.5%。

## 本机一个进程的地址空间有二十四段

<!-- 大纲 进程与内核的地址空间 -->

::: {.并排 left=58%}
![](fig/maps.svg){width=100%}

```c
    if (sscanf(line, "%lx-%lx %7s %lx %15s %lu %255[^\n]", &lo, &hi, perm, &off, dev, &ino,
               path) >= 6) {
```
:::

`smaps` 每一段先给出 `maps` 里的那一行，再跟上 `Rss` 与 `Pss`。这个程序占住 2636 KiB 地址空间，真正在物理内存上的只有 1684 KiB。

## 每一段的地址随机多少位，量得出来

![](fig/aslr.svg){width=74%}

启动两百次量出程序、映射区与 vDSO 各 28 位、栈顶 22 位、堆相对程序基址 18 位，与内核源码里的 `CONFIG_ARCH_MMAP_RND_BITS`、`STACK_RND_MASK` 和 `randomize_page(mm->brk, SZ_1G)` 逐个对上。

## brk 推一条边界，mmap 开一段映射

::: {.并排 left=52%}
![](fig/twopaths.svg){width=100%}

```c
    void *p = malloc((size_t)size);
    long kb = 0;
    int mm = p ? from_mmap(p, &kb) : -1;
```
:::

每次 `malloc(100)` 走堆，`brk` 一次推 132 KiB；把每个请求放进干净的子进程里二分，glibc 在 131049 字节这个请求上改走 `mmap`，正对着加上块头对齐之后的 131072。

## 要到 256 MiB，用上的却可以是零

::: {.并排 left=58%}
![](fig/demand.svg){width=100%}

```c
  for (long i = 0; i < n; i += 2 << 20) p[i] = 1;
  long rss2 = status_kb("VmRSS:");
  getrusage(RUSAGE_SELF, &r1);
  for (long i = 0; i < n; i += page) p[i] = 1;
  long rss3 = status_kb("VmRSS:");
```
:::

映射回来 `VmSize` 涨 262144 KiB 而 `VmRSS` 一点不涨；每 2 MiB 碰一下只带进 128 个页面，每页都碰才涨满，合计 65536 次缺页。

## 用户那一半正好 128 TiB

::: 上下
![](fig/kernel.svg){width=78%}

```c
    void *p = mmap((void *)mid, page, PROT_READ, MAP_PRIVATE | MAP_ANONYMOUS | MAP_FIXED_NOREPLACE,
                   -1, 0);
    if (p == (void *)mid) { munmap(p, page); lo = mid; }
```
:::

二分出 `mmap` 还肯受理的最高地址是 0x7ffffffff000，与内核文档一致；读内核地址得到 `SEGV_MAPERR`，读非正规地址得到的是一般保护故障，`si_addr` 是 0。

## 伙伴系统一共十一阶，最大一块 4 MiB

<!-- 大纲 内核内存分配器 -->

::: 上下
![](fig/buddy.svg){width=82%}

```c
    for (char *tok = strtok(p, " \t\n"); tok && q->n < ORDERS; tok = strtok(NULL, " \t\n"))
      q->cnt[q->n++] = atol(tok);
```
:::

`/proc/buddyinfo` 的 11 列正对着 `MAX_PAGE_ORDER` 的默认值 10，各阶的字节数加起来与 `MemFree` 一个字节不差；还连成 2 MiB 以上整块的空闲内存只占 27.1%。

## 对象缓存把一片切成等大的对象

![](fig/slab.svg){width=74%}

`dentry` 每片 4096 字节装 21 个 192 字节的对象只余 64 字节，`ext4_inode_cache` 每片 8 个页面装 28 个 1168 字节的对象同样只余 64 字节。大小整齐，于是分割与合并都不存在。

## 申请四倍于物理内存仍然成功

<!-- 大纲 内存耗尽 -->

::: {.并排 left=46%}
![](fig/oom.svg){width=100%}

```c
      char *p = mmap(NULL, (size_t)step, PROT_READ | PROT_WRITE,
                     MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
      if (p == MAP_FAILED) _exit(3);
      for (long i = 0; i < step; i += 4096) p[i] = 1;
```
:::

62 GiB 的映射要得到而常驻内存只有几兆字节，`Committed_AS` 照涨 62 GiB；在 `memory.max` 设成 64 MiB 的控制组里真把内存写满，子进程挨了 9 号信号。
