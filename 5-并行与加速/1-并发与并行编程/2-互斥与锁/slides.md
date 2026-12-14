# 互斥与锁

## 一次自增在机器上是读、改、写三步

<!-- 大纲 竞态与临界区 -->

::: {.并排 left=62%}
![](fig/race.svg){width=100%}

```c
  for (long i = 0; i < iters; i++)
    cnt++;
```
:::

读与写之间隔着一条指令，别的线程在这期间插进来就丢掉一次更新。四条线程各加一百万次，实测丢掉 53.3% 到 61.5%。

## 只用读和写：皮特森协议在本机上失效

<!-- 大纲 只靠读和写做不到 -->

::: {.并排 left=66%}
![](fig/peterson.svg){width=100%}

```c
    flag[me] = 1;
    fence();
    turn = (int)other;
    fence();
    while (flag[other] && turn == (int)other)
      ;
```
:::

两次写都还停在各自的存储缓冲里，两次读因此都看见对方没举旗。两百万轮里实测失效 12 到 32 次，补上一条内存屏障之后一次也不发生。

## 一条比较并交换把看和占合成一步

<!-- 大纲 原子指令与自旋锁 -->

::: {.并排 left=55%}
![](fig/spinlock.svg){width=100%}

```c
static void spin_lock(spin_t *l) {
  int want = 0;
  while (!atomic_compare_exchange_weak_explicit(
             &l->state, &want, 1,
             memory_order_acquire,
             memory_order_relaxed))
    want = 0;
}
```
:::

只有把 0 换成 1 的那条线程进得去，别的核在这中间插不进来。计数从此一次不多一次不少。

## 争用下吞吐不升反降

::: {.并排 left=66%}
![](fig/cost.svg){width=100%}

```c
  for (long i = 0; i < per; i++) {
    spin_lock(&lk);
    shared++;
    spin_unlock(&lk);
  }
```
:::

锁变量只有四个字节，却整条缓存行地在核之间移动。线程加到四倍，每秒加解锁次数从 8548 万掉到 1296 万。

## 让等待者只读，抢不到就歇一会儿

<!-- 大纲 让自旋别那么凶 -->

::: {.并排 left=58%}
![](fig/wait.svg){width=100%}

```c
  case TTAS:
    for (;;) {
      while (atomic_load_explicit(&bit, memory_order_relaxed))
        __builtin_ia32_pause();
      if (!atomic_exchange_explicit(&bit, 1,
                                    memory_order_acquire))
        return;
    }
```
:::

读不会让别人的副本作废，于是等待者可以各捧一份副本安静地读本地缓存；再加上失败一次就把歇的时间加倍，吞吐从每秒 1106 万涨到 6573 万。

## 排队换来公平，却换掉了吞吐

::: {.并排 left=58%}
![](fig/fair.svg){width=100%}

```c
  case TICKET: {
    int my = atomic_fetch_add_explicit(&next_ticket, 1,
                                       memory_order_relaxed);
    while (atomic_load_explicit(&serving,
                                memory_order_acquire) != my)
      __builtin_ia32_pause();
    return;
  }
```
:::

排队的两种锁完全轮流，代价是每次交接都要把数据搬到下一个核上。线程开到八条而处理器只有四个时，它们更会崩塌到每秒一两万次。

## 自旋烧掉的处理器时间与临界区一样长

<!-- 大纲 自旋与睡眠的分界 -->

::: {.并排 left=62%}
![](fig/cross.svg){width=100%}

```c
    double c0 = thread_cpu_us(), w0 = wall_us();
    lock_it();
    sc += thread_cpu_us() - c0;
    sw += wall_us() - w0;
```
:::

睡眠不管等多久都只烧掉一次睡下再被叫醒的钱，本机是 4 微秒出头，两条线正好在那里相交。墙上时间则是另一本账，自旋始终更快。

## 本机的互斥量无争用时不进内核

::: {.并排 left=60%}
![](fig/twophase.svg){width=100%}

```c
    if (sig == (SIGTRAP | 0x80)) {
      struct user_regs_struct r;
      ptrace(PTRACE_GETREGS, w, 0, &r);
      if (r.orig_rax == SYS_futex) futex++;
      ptrace(PTRACE_SYSCALL, w, 0, 0);
```
:::

父进程用 `ptrace` 在每次系统调用上停一下，数出来一条线程做十万次加解锁只发出 2 次 `futex` 调用，而那 2 次来自线程的创建与汇合。

## 内核里不能睡的地方：关中断加自旋

![](fig/kspin.svg){width=88%}

中断处理程序没有可以挂起的上下文，只能自旋；它要的若是被打断那条线程手里的锁，就会等一个永远不会解锁的自己，所以内核自旋锁先关本核中断再抢锁。

## 自适应自旋：先转一会儿再睡

<!-- 大纲 常见毛病与锁粒度 -->

::: {.并排 left=60%}
![](fig/adapt.svg){width=100%}

```c
    seed = seed * 1103515245u + 12345u;
    double len = (seed >> 16) % 10 == 0 ? 20.0 : 0.2;
    lock_it();
    guarded++;
    burn_us(len);
    unlock_it();
```
:::

九成的临界区只有 0.2 微秒、一成要 20 微秒。自适应拿到了自旋的一部分好处，却不承担它在线程多于处理器时掉一半的灾难。

## 忘记解锁、重复加锁、两把锁次序相反

::: 上下
![](fig/bugs.svg){width=92%}

```c
static void *ab(void *a) {
  (void)a;
  pthread_mutex_lock(&la);
  nap_us(20000);
  atomic_fetch_add(&reached, 1);
  pthread_mutex_lock(&lb);
```
:::

实测三者分别超时返回 `ETIMEDOUT`、由检错锁报出 `EDEADLK`、以及真的死住。死锁那一项放在子进程里跑，等满一秒就把“确实卡住”断言为预期结果。

## 一把大锁与分片的哈希表

四千零九十六个桶的哈希表上，四条线程共用一把锁时每秒 269 万次操作，比一条线程单干的 2077 万还少；按桶号分成四片是 698 万，六十四片是 1762 万，仍没追上单线程。

## 粒度变细的收益与它带来的风险

锁越细能同时进行的操作越多，可一次操作要碰的锁也越多：链表的手递手加锁要同时握住前驱和后继，哈希表扩容要同时握住新旧两张表，反序取锁的环就此回来。所以从一把大锁开始，测出哪一把真的挡住了并行再分片。
