# 无锁编程与事务内存

## 持锁的线程停下来，等它的人就一起停下来

<!-- 大纲 从锁到无锁 -->

::: {.并排 left=56%}
![](fig/stack.svg){width=100%}

```c
static void op(Ctx *c) {
  lock();
  Node *n = top;
  if (n) top = atomic_load_explicit(&n->next, memory_order_relaxed);
  unlock();
  if (!n) { c->extra++; return; }
  lock();
  atomic_store_explicit(&n->next, top, memory_order_relaxed);
  top = n;
  unlock();
}
```
:::

四条线程各占一个处理器时最坏一次等 5.4 毫秒；八条线程挤一个处理器时中位数降到 0.03 微秒，最坏一次却涨到 160 至 312 毫秒，等的是一条已经不在处理器上的线程。

## 比较并交换加重试循环

::: 上下
![](fig/cas.svg){width=86%}

```c
static Node *pop(void) {
  Node *old = atomic_load_explicit(&top, memory_order_acquire);
  for (;;) {
    if (!old) return NULL;
    Node *next = atomic_load_explicit(&old->next, memory_order_relaxed);
    if (atomic_compare_exchange_weak_explicit(
            &top, &old, next, memory_order_acq_rel, memory_order_acquire))
      return old;
    atomic_fetch_add_explicit(&retries, 1, memory_order_relaxed);
  }
}
```
:::

无锁说的是整体有进展：一次失败必然对应着另一条线程的一次成功。它不保证每条线程都有进展，那是更强的无等待。

## ABA：指针没变，栈已经不是原来那个栈

<!-- 大纲 ABA 与内存回收 -->

::: 上下
![](fig/aba.svg){width=70%}

```c
  saved = load_top();
  victim = saved.s.ptr;
  Top nw;
  nw.s.ptr = atomic_load_explicit(&victim->next, memory_order_relaxed);
  nw.s.tag = saved.s.tag + 1;
  pthread_barrier_wait(&bar);
```
:::

两条线程在两处屏障上对一次时序，实测百分之百复现。把 A 还给分配器再要回同一个地址是一种造法，根本不释放、只把同一个 A 压回去是另一种。

## 带计数的指针与双字比较并交换

::: {.并排 left=46%}
![](fig/tag.svg){width=100%}

```c
static Top load_top(void) {
  Top t;
  t.raw = __sync_val_compare_and_swap(&topw, (__int128)0, (__int128)0);
  return t;
}

static int cas_top(Top old, Top nw) {
  if (!tagged) nw.s.tag = old.s.tag;
  return __sync_bool_compare_and_swap(&topw, old.raw, nw.raw);
}
```
:::

`cmpxchg16b` 把指针和计数一起比较、一起替换，ABA 就此关死；代价是单线程吞吐从每秒 2217 万次降到 1340 万次。处理器够用时锁更快，线程多于处理器时无锁才赢。

## 谁来释放：基于时代的回收与危险指针

::: 上下
![](fig/reclaim.svg){width=92%}

```c
      Node *p;
      do {
        p = load_top().s.ptr;
        atomic_store_explicit(&hazard[c->tid], p, memory_order_seq_cst);
      } while (p != load_top().s.ptr);
```
:::

时代回收每秒 962 万次但待还队列会攒满 1024 个结点，危险指针每秒 615 万次而滞留量始终只有 2 个；一个卡住的读者把前者挡住了 56 次，后者一次也没有。

## 读-复制-更新：一次写发布整个新版本

<!-- 大纲 读多写少与硬件事务 -->

::: 上下
![](fig/rcu.svg){width=74%}

```c
    atomic_store_explicit(&fresh->n, v, memory_order_relaxed);
    atomic_store_explicit(&fresh->flags, v, memory_order_relaxed);
    atomic_store_explicit(&fresh->next, atomic_load(&old->next), memory_order_relaxed);
    atomic_store_explicit(&prev->next, fresh, memory_order_release);
```
:::

发布写之前读者看到的全是旧版本，之后全是新版本，没有中间态，所以读者不加锁也看不见改了一半的结点。

## 读者几乎零开销，写者要等一个宽限期

::: 上下
![](fig/rcubench.svg){width=96%}

```c
static double synchronize(void) {
  unsigned long was[MAXTHR];
  double t0 = now_us();
  for (int i = 1; i < nthr; i++) was[i] = atomic_load_explicit(&quiesce[i], memory_order_acquire);
  for (int i = 1; i < nthr; i++)
    while (atomic_load_explicit(&quiesce[i], memory_order_acquire) == was[i] && !*bench_stop)
      __builtin_ia32_pause();
  return now_us() - t0;
}
```
:::

去掉宽限期，读者三百毫秒里撞见 8111 次坏掉的元素；留着它，八条线程挤四个处理器时一个宽限期要七到九毫秒。

## 本机的硬件事务内存：实测，不要照搬讲义

::: 上下
![](fig/htm.svg){width=96%}

```c
static int tx_begin(Tally *t, int retry) {
  for (int i = 0; i < retry; i++) {
    while (atomic_load_explicit(&lk, memory_order_relaxed))
      __builtin_ia32_pause();
    unsigned st = _xbegin();
    if (st == _XBEGIN_STARTED) {
      if (atomic_load_explicit(&lk, memory_order_relaxed)) _xabort(0xff);
      return 1;
    }
    tally(t, st);
  }
  t->fallback++;
  lock();
  return 0;
}
```
:::

事务里把锁变量读进读集合，退回去真加锁的那条写就会把所有事务打掉。本机的 `RTM` 真的能提交，`HLE` 报告支持却一次也没有消除过锁。

## 三条路各换来了什么

![](fig/sum.svg){width=94%}

无锁换来的不是吞吐，而是没有哪一条线程能把别人堵住；读-复制-更新换来读者的零开销，代价是写者要等宽限期；硬件事务把不相交的临界区真正并行起来，冲突一来就只好回滚。
