# 虚拟内存与页面置换

## 一次缺页从头到尾，以及它分出的三条岔路

<!-- 大纲 缺页处理与请求调页 -->

::: 上下
![](fig/fault.svg){width=78%}

```c
static void handler(int s, siginfo_t *si, void *ctx) {
  (void)ctx;
  got_sig = s;
  got_code = si->si_code;
  got_addr = si->si_addr;
  siglongjmp(jb, 1);
}
```
:::

只读地碰过的匿名页全指着同一张共享零页，常驻内存一个字节也不涨；没有映射的地址给出 `SEGV_MAPERR`，只读映射上的写给出 `SEGV_ACCERR`，越过文件末尾给出 `SIGBUS`。

## 写时复制：一次写只分裂一个页

<!-- 大纲 写时复制与惰性分配 -->

::: 上下
![](fig/cow.svg){width=100%}

```c
    faults(&mi0, &ma0);
    double t0 = now();
    a[PG * 10] = 99;
    double t1 = now();
    faults(&mi1, &ma1);
```
:::

`fork` 之后子进程读 64 个页一次也不缺，写一个页只缺一次、只涨 4 KiB 私有脏页。答应 16 GiB 地址空间要几微秒，兑现 128 MiB 要 105 毫秒。

## 内存映射文件省掉一万六千次陷入和每字节一次拷贝

<!-- 大纲 内存映射文件 -->

::: 上下
![](fig/mmap.svg){width=100%}

```c
  t0 = now();
  char *m = mmap(NULL, len, PROT_READ, MAP_PRIVATE, fd, 0);
  calls2++;
  if (m == MAP_FAILED) return 1;
  for (size_t i = 0; i < len; i++) sum2 += m[i];
  munmap(m, len);
  calls2++;
```
:::

算同一个 64 MiB 文件的字节和，读写系统调用要 16385 次调用、73 毫秒，映射只要两次调用、36 毫秒，而且页表项直接指着页缓存里的那一份。

## 可实现的策略离最优差多少

<!-- 大纲 页面置换算法 -->

![](fig/replace.svg){width=62%}

二十万次带局部性的访问，页框数 20 时最优缺 19046 次，先进先出 51246 次，最近最少使用 30533 次，时钟 27128 次。页框够装下几个阶段的工作集之后四者趋近。

## 先进先出的贝拉迪异常

![](fig/belady.svg){width=64%}

同一条引用串上页框从三个加到四个，先进先出的缺页从九次涨到十次，而最近最少使用是十次降到八次。根子是先进先出不满足包含性质，不是栈算法。

## 时钟只是第二次机会的环形写法

::: 上下
![](fig/clock.svg){width=74%}

```c
      } else if (pol == 'c') {
        for (;;) {
          walked++;
          int h = hand;
          hand = (hand + 1) % nf;
          if (!refbit[h]) { victim = h; break; }
          refbit[h] = 0;
        }
      } else {
        for (;;) {
          walked++;
          int h = queue[0];
          for (int j = 1; j < qn; j++) queue[j - 1] = queue[j];
          qn--;
          if (!refbit[h]) { victim = h; break; }
          refbit[h] = 0;
          queue[qn++] = h;
        }
      }
```
:::

两种写法在每个页框数上缺页次数逐位相同，环形指针只是省掉了搬动队列；实测每找一个牺牲页平均走 1.5 到 3.1 格。

## Linux 用活跃与不活跃两条链近似

<!-- 大纲 工作集与 Linux 页回收 -->

::: 上下
![](fig/lists.svg){width=86%}

```c
static void lists(long *af, long *inf, long *aa, long *ia) {
  *af = field("/proc/meminfo", "Active(file)");
  *inf = field("/proc/meminfo", "Inactive(file)");
  *aa = field("/proc/meminfo", "Active(anon)");
  *ia = field("/proc/meminfo", "Inactive(anon)");
}
```
:::

顺序读一个 512 MiB 的文件，第一遍整批进不活跃链，第二遍整批升到活跃链。本机 `pgscan_anon` 是 0，没有交换区的机器上匿名页根本不进回收的候选。

## 大页省的是遍历和地址翻译缓存

<!-- 大纲 交换、内存压缩与大页 -->

::: {.并排 left=52%}
![](fig/huge.svg){width=100%}

```c
    madvise(p, len, huge ? MADV_HUGEPAGE : MADV_NOHUGEPAGE);
    for (size_t off = 0; off < len; off += PG) p[off] = 1;
    long pte1 = status("VmPTE");
    long anonhuge = rollup("AnonHugePages");
```
:::

同一片 512 MiB 上做两百万次随机访问，4 KiB 页每次 80 纳秒，2 MiB 页每次 42 纳秒。页表占用两边一样，因为内核为每个匿名大页留着一张拆分用的页表。

## 工作集越过可用内存，吞吐塌了四个数量级

<!-- 大纲 工作集与颠簸 -->

::: 上下
![](fig/cliff.svg){width=74%}

```c
      while (n < 20000 && t - t0 < 8.0) {
        for (int k = 0; k < 200; k++) {
          r ^= r << 13; r ^= r >> 7; r ^= r << 17;
          sink = m[(size_t)(r % (unsigned long)npage) * PG];
          n++;
        }
        t = now();
      }
```
:::

控制组的上限是 128 MiB。工作集 112 MiB 时每秒一千一百八十万次访问，512 MiB 时只剩每秒两百次，每一千次访问有 724 次要等那 790 微秒的主缺页。
