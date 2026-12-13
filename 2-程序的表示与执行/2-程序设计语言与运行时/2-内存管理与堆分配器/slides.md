# 内存管理与堆分配器

## 一个进程里各区域的地址范围

<!-- 大纲 程序内存布局与动态分配 -->

::: {.并排 left=52%}
![](fig/layout.svg){width=100%}

```c
  show("代码", (void *)(uintptr_t)main);
  show("只读数据", literal);
  show("已初始化", &initialized);
  show("未初始化", zeroed);
  show("静态局部", &once);
  show("堆", small);
  show("大块 mmap", big);
  show("匿名映射", anon);
  show("栈", &local);
```
:::

前四段的大小在链接时就定了；堆由分配器切分，栈由编译器生成的代码伸缩，指向栈帧里变量的指针只在那个函数还没返回时有效。

## 只往前推的分配器给出基线

::: 上下
![](fig/bump.svg){width=92%}

```c
void *al_malloc(size_t n) {
  void *p = heap_sbrk(round_up(n, ALIGNMENT));
  return p == (void *)-1 ? NULL : p;
}
```
:::

同一组分配序列上，它把堆推到 37.6 MiB，而同时活着的最多只有 3.45 MiB，利用率 9.2%，吞吐每秒 880 万次操作。

## 头部记下大小，脚部让人能往回找

<!-- 大纲 隐式链表与边界标记合并 -->

::: 上下
![](fig/implicit.svg){width=96%}

```c
static void write_block(block_t *b, size_t size, int alloc) {
  b->header = pack(size, alloc);
  *footer(b) = pack(size, alloc);
}
```
:::

块大小是 16 的倍数，低 4 位空着，拿一位记这个块在不在用。脚部是头部的副本，任何块都能退一个字读到前块的大小。

## 边界标记合并的四种相邻情形

::: 上下
![](fig/coalesce.svg){width=60%}

```c
  if (prev_alloc && next_alloc) {
    return b;
  } else if (prev_alloc && !next_alloc) {
    write_block(b, size + get_size(next), 0);
  } else if (!prev_alloc && next_alloc) {
    b = prev_block(b);
    write_block(b, size + get_size(b), 0);
  } else {
    size += get_size(next) + get_size(prev_block(b));
    b = prev_block(b);
    write_block(b, size, 0);
  }
```
:::

加上首次适配，利用率从 9.2% 升到 81.6%，其中头脚部占 3.0%、对齐填充占 1.8%、外部碎片占 13.7%；代价是每次分配平均探查 2413.7 个块。

## 空闲块的载荷里放一对指针

<!-- 大纲 显式链表与分离适配 -->

::: 上下
![](fig/explicit.svg){width=76%}

```c
static block_t *find_fit(size_t asize) {
  block_t *best = NULL;
  for (block_t *b = free_head; b != NULL; b = links(b)->next) {
    al_probes++;
    if (asize > get_size(b)) continue;
    if (!best_fit) return b;
    if (best == NULL || get_size(b) < get_size(best)) best = b;
    if (get_size(b) == asize) break;
  }
  return best;
}
```
:::

查找只走空闲块，探查数从 2413.7 个降到 8.2 个。链表里的前后是逻辑上的相邻，合并要找的物理邻居仍然靠头部和脚部。

## 放置、插入与合并时机的对照

![](fig/fit.svg){width=74%}

后进先出丢掉了地址顺序，利用率掉到 52.1%；改成地址有序就精确地回到第 1 步的 81.6%，但插入要沿链表找位置。延迟合并两头都不讨好。

## 按大小分桶之后小请求不必查找

::: {.并排 left=46%}
![](fig/segregated.svg){width=100%}

```c
static block_t *find_fit(size_t asize) {
  int c = size_class(asize);
  if (asize <= SMALL_MAX && bin[c] != NULL) { fast_hit++; return bin[c]; }
  for (; c < NCLASS; c++) {
    block_t *best = NULL;
    int seen = 0;
    for (block_t *b = bin[c]; b != NULL && seen < look; b = links(b)->next) {
      al_probes++;
      if (asize > get_size(b)) continue;
      if (best == NULL || get_size(b) < get_size(best)) best = b;
      seen++;
    }
    if (best != NULL) { slow_hit++; return best; }
  }
  return NULL;
}
```
:::

每次分配平均只探查 1.1 个块，利用率 84.3%，堆的大小与整条链表上的最佳适配逐字节相同。glibc 的 bins 与 tcache 就是这套东西做深的结果。

## 同一块堆上的标记清除

<!-- 大纲 垃圾回收与所有权 -->

::: 上下
![](fig/marksweep.svg){width=88%}

```c
static long sweep(void) {
  long freed = 0;
  block_t *b = heap_start;
  while (get_size(b) > 0) {
    if (is_marked(b)) { clear_mark(b); b = next_block(b); }
    else if (get_alloc(b)) {
      freed += (long)get_size(b);
      write_block(b, get_size(b), 0);
      b = next_block(coalesce(b));
    } else b = next_block(b);
  }
  return freed;
}
```
:::

根集合由程序显式注册。标记的时间与存活对象数成正比，从 0.11 毫秒涨到 3.78 毫秒；清除的时间与堆的大小走，一直是 8 毫秒上下。

## 引用计数在环上收不回来

::: {.并排 left=52%}
![](fig/refcount.svg){width=100%}

```c
static void rc_decref(obj_t *o) {
  if (o == NULL || --o->rc > 0) return;
  for (long k = 0; k < o->nref; k++) rc_decref(o->ref[k]);
  block_t *b = to_block(o);
  write_block(b, get_size(b), 0);
  coalesce(b);
  n_live--;
}
```
:::

可达性是从根算起的，而计数只看本地有多少条入边。一千个节点围成的环泄漏 48000 字节，同一块堆上跑一次标记清除就全部收回。

## 四种做法把代价放在不同的时刻

![](fig/ownership.svg){width=96%}

Rust 把每个值的丢弃时刻算在编译期，运行时的代价与手工释放相同，但共享所有权仍然要用引用计数，环照样泄漏。
