# 无锁编程与事务内存

“互斥与锁”小节的结论是锁本身并不慢，慢的是争用。锁还有一个与快慢无关的毛病：持锁的那条线程一旦停下来——被抢占、缺页、崩掉——等它的人就一起停下来，而这件事不在它们的控制之内。本小节把同一个并发栈做三遍，先用锁，再用原子指令，最后看硬件能不能把一整段访问包起来，每一遍都在同样的争用负载上量吞吐与延迟分布。读完这一节，你应当知道“无锁”的准确含义，能写出一个带 ABA 防护的无锁栈，知道一个摘下来的结点什么时候才能释放，并且明白事务内存为什么没有取代锁。

代码在 `code/` 下，`f0.c` 到 `f5.c` 各是一步，`test.py` 把结论钉进测试。数字测自一台四个逻辑处理器（两个物理核各带两个超线程）、2.2 GHz 的英特尔机器，gcc 14.2，`-O2`；吞吐取多轮里最好的一轮。锁的实现与分片锁见“互斥与锁”小节；内存序与死锁见“并发错误与内存模型”小节，下面只用不讲；一致性协议见“缓存一致性与内存一致性模型”小节；条件变量见“条件同步”小节；图形处理器上的执行与编程模型见第 7 章“AI 加速器”一节。

## 一把锁护住的栈，以及持锁者被抢占时后面的人要等多久

`f0.c` 是一个 4096 个结点的并发栈，一次操作是一次弹栈加紧接着的一次压栈，两段临界区由“互斥与锁”小节那把先测试再测试并设置的自旋锁保护。四个逻辑处理器都能用时，一条线程每秒 2231 万次操作，四条 522 万次，八条 345 万次；四条线程时延迟的中位数是 0.28 微秒，百分之九十九分位 6.63 微秒，最坏一次 5.4 毫秒。

![锁护住整个栈。右边是线程多于处理器时的时间线：T0 在临界区里被抢占，锁还攥在它手里，后面的人只能空转到时间片用完。](fig/stack.svg){width=96%}

把线程全绑到同一个逻辑处理器上，这件事看得最清楚：八条线程时中位数反而降到 0.03 微秒、百分之九十九点九分位 0.14 微秒，因为同一时刻只有一条线程在跑，它一个人进出临界区毫无争用，锁变量那条缓存行也不必在核之间来回搬——同样八条线程而四个处理器都用上时反而只有每秒 345 万次；可最坏一次要以百毫秒计，五轮实测是 160 到 312 毫秒。两头相差六个数量级：绝大多数操作根本没等，极少数等掉了一整个调度时间片，因为它们在等一条已经不在处理器上的线程放手。这类算法统称**阻塞式**（blocking）算法，一条线程可以无限期地阻止别人完成操作；病根与锁怎么实现无关，而在于临界区的所有权会被一条停下来的线程带走。

## 比较并交换加重试循环

`f1.c` 不加锁。压栈要做的是把新结点接到当前栈顶后面再改写栈顶，只有最后一步公开可见，那就用一条比较并交换做它：期望栈顶还是刚才读到的值，是就换上去，不是就重来。这个栈由 Treiber 在 1986 年的一份 IBM 技术报告里给出。

```c
static void push(Node *n) {                        /* 压栈：接到当前栈顶后面，再换栈顶 */
  Node *old = atomic_load_explicit(&top, memory_order_relaxed);
  do {
    atomic_store_explicit(&n->next, old, memory_order_relaxed);
  } while (!atomic_compare_exchange_weak_explicit(
               &top, &old, n, memory_order_release, memory_order_relaxed));
}

static Node *pop(void) {                           /* 弹栈：读出栈顶与它的后继，再换栈顶 */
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

![读出栈顶，算好新的栈顶，再用一条指令把它换掉；换不成只说明别人刚刚换成了。](fig/cas.svg){width=92%}

**无锁**（lock-free）不是“代码里没有锁”，而是一条前进保证：无论把哪条线程在哪个时刻停住，剩下的线程里总有人能在有限步内完成操作。重试循环满足它，因为一次失败必然对应着另一条线程的一次成功；但它不保证每条线程都有进展，所以无锁允许饥饿。更强的性质叫**无等待**（wait-free），要求每条线程都在有限步内完成，Herlihy 在 1991 年的论文里系统讨论了它，代价是实现复杂得多。

实测一条线程每秒 2217 万次，与锁版几乎相同且一次重试也没有；两条线程每秒 510 万次，重试 142 万次。但四条线程跑完之后完整性检查报出栈里成了一个环，结点被弄丢了——这不是实现写错，而是下一步要讲的坑。无锁队列与无锁链表沿同一条思路：单生产者单消费者的队列两头各只被一条线程写，连比较并交换都不要；多读多写的队列通行的是 Michael 和 Scott 在 1996 年给出的那一个；链表的删除要同时保证前驱与后继都没被动过，Harris 在 2001 年的做法是先在被删结点的 `next` 上打一个标记位把它逻辑删除。

## ABA：指针没变，栈已经不是原来那个栈

比较并交换只认一个值，认不出这个值被改过又改回来。**ABA 问题**就是这件事：一条线程读到栈顶是 A 便被抢占，这期间别人把 A 弹出、把 B 也弹出、又把 A 压回去，它醒来发出的比较并交换看见栈顶确实是 A 于是成功，把栈顶改成了当初记下的 B，而 B 早已不在栈上。

![受控时序下的 ABA，灰色那一段 T0 不在处理器上。](fig/aba.svg){width=96%}

`f2.c` 用两条线程和三个结点，在两处屏障上把这个时序钉死，不靠运气，实测百分之百发生。造法有两种：一种把 A 真的还给分配器再要一个，拿回了同一个地址，那里躺着的已是另一个结点；另一种根本不释放任何东西，只把同一个 A 压回去。两种都让比较并交换误判，这个区别决定了哪种修法管用：常听见的说法是“把释放推迟到没人引用为止就不会有 ABA”，第二种造法说明它只堵住了一半。真正把栈上的 ABA 关死的是给栈顶配一个只增不减的计数，把指针和计数放在相邻的 16 个字节里，用一条双字比较并交换一起换。下面的 `Top` 就是这 16 个字节的联合体，`topw` 是栈顶本身，`tagged` 置零时退化成只比较指针的旧版本。

```c
static Top load_top(void) {                        /* 16 个字节要一次读出来，否则可能读到半新半旧 */
  Top t;
  t.raw = __sync_val_compare_and_swap(&topw, (__int128)0, (__int128)0);
  return t;
}

static int cas_top(Top old, Top nw) {
  if (!tagged) nw.s.tag = old.s.tag;               /* 不带计数时，比较的只是指针 */
  return __sync_bool_compare_and_swap(&topw, old.raw, nw.raw);
}
```

![栈顶占 16 个字节，指针和计数一起比较、一起替换。](fig/tag.svg){width=92%}

本机的指令是 `cmpxchg16b`，由 `/proc/cpuinfo` 的 `cx16` 标志报告；把 16 个字节声明成 C11 的 `_Atomic` 结构体并不能得到它，本机上 `atomic_is_lock_free` 对这种对象返回假，生成的是对 libatomic 的调用。加上计数之后，同样的受控时序里比较并交换如期失败、线程重试、结果完全正确。代价是一条线程时每秒 1340 万次，比普通比较并交换的 2217 万次少四成；四条线程时每秒 361 万次，而锁版 522 万次——在这台只有两个物理核的机器上，正确的无锁栈并不比锁快。把八条线程挤到一个处理器上账才反过来：无锁版稳定在每秒 1280 万到 1320 万次、最坏一次 36 到 52 毫秒，锁版在每秒 350 万到 910 万次之间剧烈抖动、最坏一次 160 到 312 毫秒。差别不在指令贵不贵，而在于被抢占的线程会不会把别人一起堵住，抖动正是来自这一点。

## 谁来释放：安全内存回收

把结点摘下来只挡住了新来的读者，已经在里面的读者手上可能还攥着指向它的指针，于是需要**安全内存回收**（safe memory reclamation）。`f3.c` 让一半线程读栈顶、一半线程弹出一个结点归还再分配一个压进去，归还时把结点的值写成毒值。立刻归还的版本每秒 1031 万次操作，三百毫秒里读者读到 6518 次毒值，在真程序里这就是读到了已经释放的内存。

第一条路线是**基于时代的回收**（epoch-based reclamation），Fraser 在 2004 年的剑桥技术报告里给出了今天常用的这一版：有一个全局时代计数，读者进临界区时把当前时代抄到自己的槽位、离开时写回一个最大值；摘下来的结点记上当时的时代放进待还队列，回收时取所有槽位的最小值，比它更早的结点就再没人能看见了。第二条路线是**危险指针**（hazard pointer），Michael 在 2002 年的 PODC 论文里提出、2004 年发表在《IEEE 并行与分布式系统汇刊》上：每条线程有一个公开槽位，读者在解引用之前先把要看的指针写进槽位，再确认一次它仍在结构里——这一步不能省，否则它可能在发布之前就已经被摘走了。

```c
static void reclaim(Thr *t) {
  if (mode == 1) {                                 /* 基于时代：最小的宣告值以前的都没人看了 */
    unsigned long min = atomic_load_explicit(&gepoch, memory_order_relaxed);
    for (int i = 0; i < nthr; i++) {
      unsigned long a = atomic_load_explicit(&ann[i], memory_order_acquire);
      if (a < min) min = a;
    }
    int k = 0;
    for (int i = 0; i < t->nret; i++)
      if (t->stamp[i] < min) recycle(t, t->retire[i]);
      else { t->retire[k] = t->retire[i]; t->stamp[k++] = t->stamp[i]; }
    t->nret = k;
    atomic_fetch_add_explicit(&gepoch, 1, memory_order_relaxed);
  } else if (mode == 2) {                          /* 危险指针：只有被别人指着的结点留下 */
    int k = 0;
    for (int i = 0; i < t->nret; i++) {
      int pinned = 0;
      for (int j = 0; j < nthr; j++)
        if (atomic_load_explicit(&hazard[j], memory_order_acquire) == t->retire[i]) pinned = 1;
      if (pinned) t->retire[k++] = t->retire[i];
      else recycle(t, t->retire[i]);
    }
    t->nret = k;
  }
}
```

![左边按时代，右边按危险指针。蓝色是读者自己要写的那一格。](fig/reclaim.svg){width=96%}

两条路线都把读到毒值的次数压到零，代价却落在不同的地方。时代回收每秒 962 万次，几乎没比不回收慢，但滞留量由最慢的那个读者决定，实测待还队列会攒满 1024 个结点，Fraser 自己也写明这个方案严格来说不是无锁的。危险指针每秒只有 615 万次，因为读者多了一次顺序一致的写和一次确认，回收时还要拿每个待还结点对照所有槽位，换来的是滞留量始终只有 2 个结点。让一条读者卡住 200 微秒，差别更直白：时代回收的写者有 56 次因为队列满了而停下来等，危险指针一次也没有。

## 读多写少：读-复制-更新

上一步的读者还是要写一点东西的，哪怕只是一个时代号。**读-复制-更新**（read-copy update，RCU）让读者一个共享状态都不写，McKenney 和 Slingwine 在 1998 年的论文里提出它，今天在 Linux 内核里用得极广：写者不就地改，而是复制一份改好，改完用一次写把新版本整个发布出去，等到所有在发布之前就开始的读者都离开，才释放旧版本。

```c
    atomic_store_explicit(&fresh->n, v, memory_order_relaxed);        /* 复制一份改好 */
    atomic_store_explicit(&fresh->flags, v, memory_order_relaxed);
    atomic_store_explicit(&fresh->next, atomic_load(&old->next), memory_order_relaxed);
    atomic_store_explicit(&prev->next, fresh, memory_order_release);  /* 一次写发布整个新版本 */
```

![复制、发布、等宽限期、再释放。](fig/rcu.svg){width=90%}

关键在那一次**发布写**（committing write）：它之前读者看到的全是旧版本，之后全是新版本，没有中间态，所以读者不加锁也不会看见改了一半的结点。代价是这个结构必须能靠单个指针的一次写完成更新，要求就地修改或者双向遍历的结构就不行。第三步那个等待叫**宽限期**（grace period），内核里的判据是上下文切换：读者侧临界区里不许阻塞，所以一个核切换过一次就说明它已经不在任何读者侧临界区里。用户态看不见核的切换，`f4.c` 于是让每条读者线程走完一遍链表就把自己的计数加一。

```c
static double synchronize(void) {
  unsigned long was[MAXTHR];
  double t0 = now_us();
  for (int i = 1; i < nthr; i++) was[i] = atomic_load_explicit(&quiesce[i], memory_order_acquire);
  for (int i = 1; i < nthr; i++)                   /* 0 号是写者自己，不必等 */
    while (atomic_load_explicit(&quiesce[i], memory_order_acquire) == was[i] && !*bench_stop)
      __builtin_ia32_pause();                      /* 读者都收摊了就不必再等 */
  return now_us() - t0;
}
```

![读多写少的链表上，四条与八条线程各完成了多少次遍历与更新。](fig/rcubench.svg){width=96%}

一条写者反复替换 64 个元素的链表中的一个，总是把元素的两个字段写成相同的值，读者遍历整张表并检查这个不变量。四条线程、三百毫秒：自旋锁版遍历 72 万次、更新 38 万次；读写锁版的遍历次数与它相当，更新却只有 0.9 万次，读者把写者饿得几乎进不去；读-复制-更新版遍历 169 万次、更新 22 万次，不变量一次也没被破坏，一个宽限期平均只要几微秒。八条线程挤四个处理器时差距拉开到 52 万对 229 万。把宽限期去掉、发布完就立刻释放旧版本，读者撞见 8111 次坏掉的元素；代价则是八条线程时一个宽限期要七到九毫秒，三百毫秒里写者只发出了四十来次更新，所以它只适合读远多于写而且写不急的场合。

Linux 给读者的接口是 `rcu_read_lock`、`rcu_read_unlock` 与 `rcu_dereference`，给写者的是 `rcu_assign_pointer`、`synchronize_rcu` 与 `call_rcu`；按内核文档（docs.kernel.org，页面标注 7.4.0-rc6）的说法，读者侧临界区里阻塞是非法的，`synchronize_rcu` 一直阻塞到所有先于它存在的读者侧临界区都已结束。同一族里还有允许读者阻塞的 SRCU 和**顺序锁**（seqlock），后者让写者在改动前后各把序号加一，读者读序号、读数据、再读一次序号，变过就重来。

## 让硬件把一整段访问包起来：事务内存

前面每一步都要程序员自己想清楚哪一次写是发布写、哪个结点还有人引用。**事务内存**（transactional memory）把一段访问整个标成一个事务，系统保证它要么整段生效要么完全没发生过，硬件实现由 Herlihy 和 Moss 在 1993 年的 ISCA 论文里提出。它从数据库借来三条语义：**原子性**（atomicity），提交时事务里所有的写一起生效，中止时一条也不生效；**隔离性**（isolation），提交之前别人看不见事务里的任何写；**可串行化**（serializability），所有事务看上去按某个串行次序提交。由此多出两样锁给不了的东西：**失败原子性**（failure atomicity），临界区中途出异常时整段回滚，不必手写撤销代码、也不会留下没人解的锁；以及**可组合性**（composability），两个各自正确的事务嵌在一起仍然正确，由最外层那个界定原子性范围，而两段各自正确的加锁代码组合起来可能死锁。

实现上要回答两个问题。**版本管理**（data versioning）上，急切的做法直接改内存并维护撤销日志，提交快而中止慢；惰性的做法把写攒在写缓冲里，中止快而提交慢。**冲突检测**（conflict detection）上，悲观的做法每次访存都查，发现得早但没有前进保证；乐观的做法到提交时才查，保证有人能前进但干过的活白干。纯软件实现（例如英特尔的 McRT）靠编译器在每次访存前后插入屏障代码记录读写集合与版本号，代价是慢上 1.8 到 5.6 倍；硬件实现把版本管理放进缓存，给每条缓存行加两位记它在不在本事务的读写集合里，冲突检测直接借一致性协议。

![缓存行上多出的两位，以及本机四条线程的实测。](fig/htm.svg){width=98%}

本机是不是真有必须查过再说，不能照搬讲义上那句“现代处理器都有”。`f5.c` 先读 CPUID 第 7 号叶子，`RTM` 位与 `HLE` 位都是 1，再真的跑一个空事务，确实提交了。

```c
static int tx_begin(Tally *t, int retry) {
  for (int i = 0; i < retry; i++) {
    while (atomic_load_explicit(&lk, memory_order_relaxed))
      __builtin_ia32_pause();                      /* 锁被人拿着，等它放开再试，否则必中止 */
    unsigned st = _xbegin();
    if (st == _XBEGIN_STARTED) {
      if (atomic_load_explicit(&lk, memory_order_relaxed)) _xabort(0xff);  /* 把锁读进读集合 */
      return 1;
    }
    tally(t, st);
  }
  t->fallback++;
  lock();
  return 0;
}
```

事务里读一次锁变量这句不能省：退回去真加锁的线程会写它，这条写让所有把它读进读集合的事务中止，于是“有人真拿着锁”和“事务在跑”不会同时成立。这个套路就是**推测锁消除**（speculative lock elision）的内核，由 Rajwar 和 Goodman 在 2001 年的 MICRO 论文里提出：很多锁在动态执行中其实不必要，那就先假定不必要，靠一致性协议查冲突，错了整段回滚。

四条线程各改自己那条缓存行时，加锁版每秒 1191 万次，事务版每秒 6788 万次，提交率 99.9%，三百毫秒里只有 15 次真的退回去加了锁，而源代码里那把锁一个字也没改。四条线程都改同一个数时反过来，加锁版每秒 1261 万次，事务版每秒 565 万次，提交率只有 17.9%，中止里绝大多数是冲突：真有冲突时事务要先乐观地干一遍、回滚、重来，最后还是得串行。容量也要自己量，写两三百条缓存行还能稳稳提交，写到三百到五百条之间就再也提交不了，中止状态里的容量位证实了这一点，而这与本机 32 KiB 的一级数据缓存对得上；碰到还没映射进来的页更干脆，200 次里一次也提交不了，因为缺页要进内核。`HLE` 那一位则是个反面教材：本机的 CPUID 报告支持它，实测却一次也没有消除过锁，因为 `XACQUIRE` 与 `XRELEASE` 复用的是 `REPNE` 与 `REPE` 两个老前缀的编码，不支持这项特性的处理器直接忽略它们。事务内存之所以没有取代锁，原因不在语义而在代价结构：硬件实现受缓存容量限制、受一切会陷入内核的事情干扰、而且不保证前进，必须保留一条加锁的后路，于是程序里同时存在两条路径，正确性要在两条路上都成立。

## 回头看这条线

| 做法 | 读者的代价 | 写者的代价 | 换来的东西 | 新引入的坑 |
| --- | --- | --- | --- | --- |
| 一把锁 | 一次加解锁 | 一次加解锁 | 简单、显然正确 | 持锁者停下来就全体停下来 |
| 比较并交换加重试 | 一条原子指令 | 原子指令加重试 | 整体有进展 | ABA、内存回收 |
| 带计数的指针 | 一条双字指令 | 一条双字指令 | ABA 关死 | 单线程吞吐少四成 |
| 基于时代的回收 | 写一个时代号 | 扫一遍槽位 | 释放变安全 | 滞留量没有上界 |
| 危险指针 | 发布加确认 | 逐个对照槽位 | 滞留量有上界 | 吞吐掉三分之一 |
| 读-复制-更新 | 不写任何共享状态 | 复制、发布、等宽限期 | 读者几乎零开销 | 宽限期可能很久 |
| 硬件事务内存 | 事务提交 | 事务提交 | 不相交的临界区并行 | 冲突即回滚，必须留后路 |

![同一个并发栈，处理器够用与不够用两种情形下的吞吐与最坏延迟。锁把“谁能动这块数据”说死，代价是把线程的命运绑在一起；无锁解开这个绑定，代价是程序员要自己回答两个本来由锁顺手回答的问题——值变没变过，以及谁还在看。](fig/sum.svg){width=96%}

## 参考来源

- 斯坦福大学 CS149 与卡内基梅隆大学 15-418（2025 年秋、2026 年秋）细粒度同步与事务内存三讲，无锁与阻塞式算法的定义、ABA 的时序、双字比较并交换与危险指针、事务内存的语义与实现
- 麻省理工学院 6.1810（2026 年秋）RCU 讲次与 6.828（2011 年秋）无锁协调讲次，读写锁在多核上的崩塌、读-复制-更新与宽限期、ABA 的内存重用形态、顺序锁
- 南京大学《操作系统：设计与实现》（2023、2024 年春）7.3 讲与加州大学伯克利分校 CS162（2026 年秋）第 8 讲，无锁栈的重试循环与读多写少的内核对象
- 斯坦福大学 CS110（2013 年冬）同步二、三两讲与苏黎世联邦理工学院《Computer Architecture》（2025 年秋）第 31 讲，复制后换指针、事务的读写集合与推测锁消除
- R. K. Treiber，"Systems Programming: Coping with Parallelism"，IBM Almaden 研究报告 RJ 5118，1986 年
- Maurice Herlihy，"Wait-Free Synchronization"，*ACM Transactions on Programming Languages and Systems* 第 13 卷第 1 期 124 至 149 页，1991 年 1 月
- Maged M. Michael，"Safe Memory Reclamation for Dynamic Lock-Free Objects Using Atomic Reads and Writes"，PODC 2002；同作者 "Hazard Pointers: Safe Memory Reclamation for Lock-Free Objects"，*IEEE Transactions on Parallel and Distributed Systems* 第 15 卷第 6 期 491 至 504 页，2004 年 6 月
- Keir Fraser，"Practical Lock-Freedom"，剑桥大学技术报告 UCAM-CL-TR-579，2004 年 2 月，第 5.2.3 节 Epoch-based reclamation
- Paul E. McKenney 和 John D. Slingwine，"Read-Copy Update: Using Execution History to Solve Concurrency Problems"，*Parallel and Distributed Computing and Systems*，1998 年 10 月，509 至 518 页
- Linux 内核文档 docs.kernel.org 的 RCU 一章（页面标注版本 7.4.0-rc6）的 `whatisRCU` 与 `checklist` 两节
- Maurice Herlihy 和 J. Eliot B. Moss，"Transactional Memory: Architectural Support for Lock-Free Data Structures"，ISCA 1993
- Ravi Rajwar 和 James R. Goodman，"Speculative Lock Elision: Enabling Highly Concurrent Multithreaded Execution"，MICRO 2001
- Maged M. Michael 和 Michael L. Scott，"Simple, Fast, and Practical Non-Blocking and Blocking Concurrent Queue Algorithms"，PODC 1996；Timothy L. Harris，"A Pragmatic Implementation of Non-Blocking Linked-Lists"，DISC 2001
- C++ 标准委员会文件 P2530 与 P2545，把危险指针与读-复制-更新写成标准库设施的提案
- 本机的 `/proc/cpuinfo`、`lscpu` 与 CPUID 第 7 号叶子，以及 `code/` 下各程序的输出

本小节的图均为本书自绘，源文件在 `fig/` 目录；代码在 `code/` 目录。
