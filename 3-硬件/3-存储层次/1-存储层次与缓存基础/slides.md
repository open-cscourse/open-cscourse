# 存储层次与缓存基础

## 处理器要等内存

<!-- 大纲 为什么需要缓存 -->

![](fig/hier.svg){width=72%}

主存的访问延迟是缓存的几十倍，所以在处理器和主存之间放入小而快的缓存，把最近用过的数据留在里面。每一层都是下一层的缓存。

## 局部性

::: {.并排 left=50%}
![](fig/locality.svg){width=100%}

```c
// 第 i 行第 j 列的元素在以 base 为起点的 n×n 矩阵里的字节地址（行优先存放）
static uint32_t at(uint32_t base, int n, int i, int j) {
  return base + (uint32_t)(i * n + j) * ELEM;
}

void trace_rows(int n) {
  for (int i = 0; i < n; i++)
    for (int j = 0; j < n; j++)
      cache_access(LOAD, at(0, n, i, j));
}

void trace_cols(int n) {
  for (int j = 0; j < n; j++)
    for (int i = 0; i < n; i++)
      cache_access(LOAD, at(0, n, i, j));
}
```
:::

访存记录是按时间排列的一串读写地址，由 C 程序生成。行优先遍历连续 8 次落在同一个块里，列优先遍历每次换一个块。

## 每次访存都等主存

<!-- 大纲 从没有缓存到直接映射 -->

::: {.并排 left=45%}
![](fig/baseline.svg){width=100%}

```c
void cache_access(int is_write, uint32_t addr) {
  (void)is_write; (void)addr;      // 没有缓存，读写和地址都不影响时间
  accesses++;
  cycles += MEM_TIME;
}
```
:::

最简单的模拟器没有缓存，每次访存都付出 100 个周期，128×128 的矩阵乘法共 4210688 次访存，这是后面所有改进要比较的基线。

## 地址分成标记、索引和块内偏移

![](fig/addr.svg){width=84%}

块大小为 64 字节、缓存有 512 行时，地址的低 6 位选择块内的字节，中间 9 位选择行，高 17 位作为标记保存在行里，用来区分共用同一行的块。

## 直接映射缓存

::: {.并排 left=48%}
![](fig/direct.svg){width=100%}

```c
void cache_access(int is_write, uint32_t addr) {
  (void)is_write;
  uint32_t index = (addr >> BLOCK_BITS) & (SETS - 1);
  uint32_t tag = addr >> (BLOCK_BITS + INDEX_BITS);
  Line *l = &lines[index];
  if (l->valid && l->tag == tag) {
    hits++;
    cycles += HIT_TIME;
  } else {
    misses++;
    l->valid = 1;
    l->tag = tag;
    cycles += HIT_TIME + MEM_TIME;
  }
}
```
:::

每个块只能放在索引指定的那一行。按行遍历命中率为 7/8，按列遍历一次也不命中。

## 组相联

<!-- 大纲 组相联与 LRU 替换 -->

::: {.并排 left=50%}
![](fig/assoc.svg){width=100%}

```c
void cache_access(int is_write, uint32_t addr) {
  (void)is_write;
  uint32_t index = (addr >> BLOCK_BITS) & (SETS - 1);
  uint32_t tag = addr >> (BLOCK_BITS + INDEX_BITS);
  for (int w = 0; w < WAYS; w++) {
    Line *l = &lines[index][w];
    if (l->valid && l->tag == tag) {
      hits++;
      cycles += HIT_TIME;
      return;
    }
  }
  misses++;
  Line *l = &lines[index][next_way[index]];
  next_way[index] = (next_way[index] + 1) % WAYS;
  l->valid = 1;
  l->tag = tag;
  cycles += HIT_TIME + MEM_TIME;
}
```
:::

同一组里的 4 路同时比较标记，两个索引相同的块不再互相替换，缺失时按先进先出的顺序替换。

## LRU 替换

::: {.并排 left=42%}
![](fig/lru.svg){width=100%}

```c
  now++;
  Line *victim = &lines[index][0];
  for (int w = 0; w < WAYS; w++) {
    Line *l = &lines[index][w];
    if (l->valid && l->tag == tag) {
      hits++;
      l->used = now;
      cycles += HIT_TIME;
      return;
    }
    if (l->used < victim->used) victim = l;
  }
  misses++;
  victim->valid = 1;
  victim->tag = tag;
  victim->used = now;
  cycles += HIT_TIME + MEM_TIME;
}
```
:::

每一路记录最近使用的时刻，缺失时替换时刻最小的一路。热点块不会被轮流替换误换出去，在测试的访问序列上命中数从 300 次提高到 399 次。

## 写回与写分配

<!-- 大纲 写策略、缺失分类与两级缓存 -->

::: {.并排 left=52%}
![](fig/writeback.svg){width=100%}

```c
  Line *victim = &lines[index][0];
  for (int w = 0; w < WAYS; w++) {
    Line *l = &lines[index][w];
    if (l->valid && l->tag == tag) {
      hits++;
      l->used = now;
      if (is_write) l->dirty = 1;
      cycles += HIT_TIME;
      return;
    }
    if (l->used < victim->used) victim = l;
  }
  misses++;
  if (victim->valid && victim->dirty) {
    writebacks++;
    cycles += MEM_TIME;
  }
  victim->valid = 1;
  victim->dirty = is_write;
  victim->tag = tag;
  victim->used = now;
  cycles += HIT_TIME + MEM_TIME;
```
:::

编号 1 的写命中只改缓存并置脏位，编号 2 的写缺失先取块，编号 3 在替换脏块时写回主存。连续写 64 KiB 只写回 512 次，写穿要访问主存 8192 次。

## 缺失的三种原因

::: {.并排 left=40%}
![](fig/classify.svg){width=100%}

```c
// 在对照用的全相联缓存里访问一次，返回是否命中
static int fully_associative(uint32_t block) {
  int victim = 0;
  for (int i = 0; i < CAPACITY; i++) {
    if (fa_used[i] && fa_block[i] == block) {
      fa_used[i] = now;
      return 1;
    }
    if (fa_used[i] < fa_used[victim]) victim = i;
  }
  fa_block[victim] = block;
  fa_used[victim] = now;
  return 0;
}
```

```c
  misses++;
  if (!seen[block]) compulsory++;
  else if (fa_hit) conflict++;
  else capacity++;
  seen[block] = 1;
```
:::

用一个同样容量的全相联缓存做对照，把缺失分成强制、容量和冲突三类。256×256 按列遍历的缺失几乎都是冲突缺失，1024×1024 的则几乎都是容量缺失。

## 两级缓存与平均访存时间

::: {.并排 left=50%}
![](fig/twolevel.svg){width=100%}

```c
static int access_level(int lvl, uint32_t addr, int is_write, int demand) {
  if (lvl == LEVELS) return MEM_TIME;
  Cache *c = &cache[lvl];
  uint32_t block = addr >> BLOCK_BITS;
  uint32_t index = block % c->sets, tag = block / c->sets;
  Line *set = &c->lines[index * c->ways];
  now++;
  Line *victim = &set[0];
  for (int w = 0; w < c->ways; w++) {
    Line *l = &set[w];
    if (l->valid && l->tag == tag) {
      if (demand) c->hits++;
      l->used = now;
      if (is_write) l->dirty = 1;
      return c->hit_time;
    }
    if (l->used < victim->used) victim = l;
  }
  if (demand) c->misses++;
  if (victim->valid && victim->dirty)
    access_level(lvl + 1, (victim->tag * c->sets + index) << BLOCK_BITS, 1, 0);
  int t = c->hit_time + access_level(lvl + 1, addr, 0, demand);
  victim->valid = 1;
  victim->dirty = is_write;
  victim->tag = tag;
  victim->used = now;
  return t;
}
```
:::

一级缓存缺失时到二级缓存查找，二级也缺失才访问主存。朴素矩阵乘法的平均访存时间从一级缓存的 55.1 个周期降到 10.2 个周期。

## 行优先与列优先遍历

<!-- 大纲 用访存记录测量命中率 -->

::: {.并排 left=45%}
![](fig/traverse.svg){width=100%}

```c
void trace_rows(int n) {
  for (int i = 0; i < n; i++)
    for (int j = 0; j < n; j++)
      cache_access(LOAD, at(0, n, i, j));
}

void trace_cols(int n) {
  for (int j = 0; j < n; j++)
    for (int i = 0; i < n; i++)
      cache_access(LOAD, at(0, n, i, j));
}
```
:::

同样遍历 256×256 的矩阵，行优先的命中率是 87.5%，平均每次访存 16.5 个周期，列优先的命中率是 0，平均每次 104 个周期。

## 分块矩阵乘法

::: {.并排 left=40%}
![](fig/tiling.svg){width=100%}

```c
void trace_blocked(int n, int b) {
  uint32_t A = 0, B = n * n * ELEM, C = 2 * n * n * ELEM;
  for (int ii = 0; ii < n; ii += b)
    for (int jj = 0; jj < n; jj += b)
      for (int kk = 0; kk < n; kk += b)
        for (int i = ii; i < ii + b; i++)
          for (int j = jj; j < jj + b; j++) {
            cache_access(LOAD, at(C, n, i, j));
            for (int k = kk; k < kk + b; k++) {
              cache_access(LOAD, at(A, n, i, k));
              cache_access(LOAD, at(B, n, k, j));
            }
            cache_access(STORE, at(C, n, i, j));
          }
```
:::

分块让每一步用到的三个 16×16 小块留在缓存里，命中率从 49.3% 升到 99.2%，平均访存时间降为原来的十分之一。

## 在真实机器上测出缓存的大小

<!-- 大纲 在真实机器上测量 -->

::: {.并排 left=58%}
![](fig/latency.svg){width=100%}

```c
static double measure(Node *a, size_t steps) {
  double best = 1e30;
  for (int t = 0; t < TRIALS; t++) {
    size_t p = 0;
    double t0 = now_ns();
    for (size_t i = 0; i < steps; i++) p = a[p].next;
    double dt = (now_ns() - t0) / steps;
    if (p == (size_t)-1) puts("");
    if (dt < best) best = dt;
  }
  return best;
}
```
:::

指针追逐让每次访问都依赖上一次的结果，测得的就是延迟。曲线上的台阶对应 32 KiB 的一级缓存、256 KiB 的二级缓存和主存，数据来自一台 Xeon 2.20 GHz 的虚拟机。
