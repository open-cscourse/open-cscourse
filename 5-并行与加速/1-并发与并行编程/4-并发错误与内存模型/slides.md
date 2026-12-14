# 并发错误与内存模型

## 一次转账是两个读改写，交错起来就少掉一笔

::: {.并排 left=56%}
![](fig/race.svg){width=100%}

```c
static void transfer(int from, int to, long amt) {   /* 没有任何同步的转账 */
  acc[from].bal -= amt;                              /* 读出余额、减、写回 */
  acc[to].bal += amt;                                /* 另一个账户同样是读改写 */
  if (logging) fprintf(sink, "%d %d %ld\n", from, to, amt);
}
```
:::

`acc[from].bal -= amt` 不是一条指令，而是读出、减一、写回三件事。两条线程的六件事一交错，后写回的那个就把前一个盖掉。

## 同样的输入跑一百次，有多少个答案

![](fig/runs.svg){width=60%}

一条线程时结果唯一，每条压到一百笔时一百次试验也全对；线程和次数一加上去，同样的输入几乎每次都给出一个新的答案。并发程序的结果不只是输入的函数，还是调度的函数。

## 按转账方向取锁，两条线程就能互相等死

<!-- 大纲 死锁 -->

::: {.并排 left=42%}
![](fig/progress.svg){width=100%}

```c
    pthread_mutex_lock(&acc[from].lk);               /* 先锁转出方 */
    atomic_fetch_add(&holding, 1);
    if (gap) usleep((useconds_t)gap);                /* 把“各自举着一把锁”的窗口撑开 */
    pthread_mutex_lock(&acc[to].lk);                 /* 再锁转入方，对方正握着它 */
    acc[from].bal -= 1;
    acc[to].bal += 1;
    pthread_mutex_unlock(&acc[to].lk);
    atomic_fetch_sub(&holding, 1);
    pthread_mutex_unlock(&acc[from].lk);
```
:::

T0 按 0、1 的次序取锁，T1 按 1、0，各拿到第一把之后都去要对方手里的第二把。把窗口用一毫秒撑开则一笔也完不成，不撑开也只走几十到几百笔。

## 把四个必要条件逐条拿掉

::: {.并排 left=52%}
![](fig/fixes.svg){width=100%}

```c
    case ORDER:                                     /* 两条线程取锁的次序从此一致 */
      pthread_mutex_lock(&acc[lo].lk);
      pthread_mutex_lock(&acc[hi].lk);
      both(from, to);
      pthread_mutex_unlock(&acc[hi].lk);
      pthread_mutex_unlock(&acc[lo].lk);
      break;
    case ATONCE:                                    /* 拿不齐就一把也不留下 */
      pthread_mutex_lock(&gate);
      pthread_mutex_lock(&acc[from].lk);
      pthread_mutex_lock(&acc[to].lk);
      pthread_mutex_unlock(&gate);
      both(from, to);
      pthread_mutex_unlock(&acc[to].lk);
      pthread_mutex_unlock(&acc[from].lk);
      break;
```
:::

Coffman 等人 1971 年的综述把死锁的必要条件归成互斥、等待、不可抢占与循环等待四条。定序取锁破的是循环等待，大门锁破的是持有并等待。

## 尝试加锁加回退，以及把资源改成可共享

```c
    case BACKOFF:                                   /* 第二把拿不到就放掉第一把重来 */
      for (;;) {
        pthread_mutex_lock(&acc[from].lk);
        if (pthread_mutex_trylock(&acc[to].lk) == 0) break;
        pthread_mutex_unlock(&acc[from].lk);
        atomic_fetch_add(&retries, 1);
        for (unsigned long d = xorshift(&seed) % 64; d; d--) sched_yield();
      }
      both(from, to);
      pthread_mutex_unlock(&acc[to].lk);
      pthread_mutex_unlock(&acc[from].lk);
      break;
```

回退破的是不可抢占，前提是已经做过的事撤销得起。第四种修法把余额改成原子变量，破的是互斥，代价是一次转账不再是不可分割的动作。

## 等待图在死锁形成的那一刻报出环

::: {.并排 left=52%}
![](fig/waitgraph.svg){width=100%}

```c
static int in_cycle(int me) {
  int at = me;
  for (int step = 0; step < NT; step++) {
    int lk = waitfor[at];
    if (lk < 0 || owner[lk] < 0) return 0;           /* 链断了，此刻没有循环等待 */
    at = owner[lk];
    if (at == me) return 1;
  }
  return 0;
}
```
:::

等待图的结点是线程，边是“我阻塞在它手里的锁上”。实测在第 2 到第 69 笔之间报出环，用时不到一毫秒，而不是靠超时去猜。

## 检测之后怎么恢复，以及银行家算法为什么少用

恢复的三条路是终止、强行收回与回滚，都要求被打断的线程承受得起。实测发现环就退回去重来，四十万笔全部跑完，代价是途中回滚了几千到几万次，比定序取锁慢两到六倍。银行家算法要求每个任务预先报出最大需求，而一条线程要用到哪些锁往往取决于它读到的数据，这个前提通常给不出来。

## 互相谦让，谁也走不动

::: {.并排 left=52%}
![](fig/livelock.svg){width=100%}

```c
  for (long a = 0; a < natt; a++) {
    meet(&n);
    if (skip > 0) skip--;                            /* 这一轮主动不举旗 */
    else atomic_store(&flag[me], 1);                 /* 举起自己的旗子 */
    meet(&n);
    int up = atomic_load(&flag[me]), theirs = atomic_load(&flag[other]);
    meet(&n);                                        /* 两边都看过了才动手 */
    if (up && !theirs) {
      atomic_fetch_add(&progress, 1);                /* 进去了，这才算一次进展 */
    } else if (up) {                                 /* 对方也举着，那我让一下 */
      atomic_fetch_add(&yields, 1);
      if (randomize) skip = (long)(xorshift(&s) % 4);
    }
    atomic_store(&flag[me], 0);
    meet(&n);
  }
```
:::

两边每一轮都看见对方举着旗子，于是一起放下重来，二十万次尝试的进展恰好是零。线程一直在跑、处理器是满的，完成的工作却没有，这就是活锁；打破对称靠随机化。

## 自旋锁下等不到的次数分布

![](fig/starve.svg){width=60%}

四条线程一秒内拿到锁的总次数相差不到两倍，看平均值像是公平的，难看的是尾部，而一个请求的最坏延迟正由尾部决定。要消除饥饿就得让锁记住先来后到。

## 压力测试放行的程序，消毒器一次就按住

<!-- 大纲 并发错误的检测与测试 -->

```text
WARNING: ThreadSanitizer: data race
  Read of size 8 at 0x... by thread T2:
    #0 transfer b0.c:13
  Previous write of size 8 at 0x... by thread T1:
    #0 transfer b0.c:14
  Location is global 'acc' of size 256
```

线程消毒器给每次访存和每次同步操作插桩，用向量时钟维护先行发生关系。它报出竞争用的正是“两条线程各一百笔”这个配置，而同样的配置连跑一百次试验，十组里有八组一次也不出错。代价是单线程无争用时慢约十七倍。

## 锁集、先行关系与采样，各有各的漏报

锁集法记录每个变量被访问时所持锁的交集，交集一空就报警，却把非锁的同步也当成竞争；先行关系法表达力更强，但只认得这次执行里实际发生的交错；采样法开销最小，漏得也最多。三类都只能证明有、不能证明无。对 105 个真实并发缺陷的研究指出，非死锁缺陷里九成七属于原子性违反或顺序违反，所以消毒器干净不等于程序正确。

## 用普通变量发布数据，等待被编译器整个删掉

<!-- 大纲 语言内存模型与原子操作 -->

::: {.并排 left=48%}
![](fig/publish.svg){width=100%}

```c
__attribute__((noinline)) static long wait_plain(void) {
  long n = 0;
  while (!flag_plain) n++;
  return n;
}
__attribute__((noinline)) static long wait_vol(void) {
  long n = 0;
  while (!flag_vol) n++;                             /* volatile 挡住了提取，但没有定序 */
  return n;
}
__attribute__((noinline)) static long wait_barrier(void) {
  long n = 0;
  while (!flag_plain) { n++; __asm__ volatile("" ::: "memory"); }   /* 优化屏障 */
  return n;
}
__attribute__((noinline)) static long wait_atomic(void) {
  long n = 0;
  while (!atomic_load_explicit(&flag_atomic, memory_order_acquire)) n++;
  return n;
}
```
:::

`-O2` 下这个等待被整个删掉，线程一圈没转就读到了旧值。`volatile` 和优化屏障挡得住编译器，挡不住定序。

## 数据竞争是未定义行为，不是“结果不确定”

C11 的 5.1.2.4 第 25 段规定，两个分属不同线程的冲突动作之间若没有先行发生关系且至少一个不是原子的，这次执行就含有数据竞争，而任何这样的数据竞争导致未定义行为。反过来，无数据竞争的程序表现得如同各线程的操作被简单交错执行。在 x86-64 上宽松序与获取释放序编出的访存指令完全相同，差别只在编译器被允许做什么；无争用时一次普通读改写约 2 纳秒，一次原子读改写约 7 纳秒，加放一次锁在 10 到 17 纳秒之间。
