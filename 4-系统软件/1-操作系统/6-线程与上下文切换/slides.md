# 线程与上下文切换

## 线程共享地址空间，各有自己的栈与 errno

<!-- 大纲 线程与多任务 -->

::: 上下
![](fig/shared.svg){width=58%}

```c
  rec[i].g = &gvar, rec[i].heap = heap, rec[i].stk = &local, rec[i].err = &errno;
  rec[i].pid = getpid(), rec[i].tid = gettid(), rec[i].fd = -1;
  if (i == 1) rec[i].fd = open("/dev/null", O_RDONLY);
```
:::

实测两条线程的 `getpid`、全局变量地址、堆对象地址与工作目录都相同，而栈上局部变量与 `&errno` 的地址各不相同。创建一条线程 41.5 微秒，创建一个进程 428 微秒。

## 让一条执行流停下来只要存七个值

<!-- 大纲 上下文切换 -->

::: {.并排 left=46%}
![](fig/switch.svg){width=100%}

```asm
sw:
        pushq   %rbp
        pushq   %rbx
        pushq   %r12
        pushq   %r13
        pushq   %r14
        pushq   %r15
        movq    %rsp, (%rdi)
        movq    (%rsi), %rsp
        popq    %r15
        popq    %r14
        popq    %r13
        popq    %r12
        popq    %rbx
        popq    %rbp
        ret
```
:::

六个被调用者保存寄存器加一个栈指针，一共 56 个字节；程序计数器不必存，因为 `ret` 取走的正是另一条执行流压下的返回地址。实测一次切换 12 个周期。

## 给一条没跑过的执行流伪造第一现场

::: 上下
![](fig/fake.svg){width=66%}

```c
  void **sp = (void **)(c->stack + CO_STK);
  *--sp = (void *)sw_start;
  *--sp = 0;
  *--sp = 0;
  *--sp = arg;
  *--sp = (void *)entry;
  *--sp = 0;
  *--sp = 0;
  c->sp = sp;
```
:::

栈顶那七个格子就是六条 `popq` 加一条 `ret` 会读走的东西。参数藏进 `%r12`、入口藏进 `%r13`，再由两条指令的跳板接上，因为 `sw` 不恢复传参用的 `%rdi`。

## 轮流让出，一条不让出就全停

::: 上下
![](fig/coop.svg){width=62%}

```c
void co_yield(void) {
  int prev = co_cur, next = co_next();
  if (next < 0 || next == prev) return;
  co_cur = next;
  co_switches++;
  sw(&co[prev].sp, &co[next].sp);
}
```
:::

六十行的协作式调度器，实测一次切换 12.8 纳秒，三条执行流严格交替。但它靠自觉：一条占住处理器 300 毫秒不让出，另外两条在这 300 毫秒里一步也没推进。

## 内核线程真的在并行

::: {.并排 left=46%}
![](fig/par.svg){width=92%}

```c
  volatile long c = 0;
  double t = now();
  while (now() - t < spin_secs)
    for (int k = 0; k < 2000; k++) c++;
  done[me] = c;
```
:::

墙上时间始终是 0.40 秒而处理器时间从 0.40 涨到 1.24 秒，这就是并行的证据。代价是一条线程写坏地址就带走整个进程，而四个进程里只死一个。

## 从 12 个周期到八千个周期

![](fig/ladder.svg){width=92%}

多出来的不是寄存器，而是陷入与返回、调度器的决定、浮点与向量那 832 个字节，以及换地址空间的 990 个周期。实测两条线程往返 20000 次恰好发生 20000 次切换，自愿 11562 次、被动 8438 次。

## 切换把工作集赶出一级缓存

::: {.并排 left=52%}
![](fig/cache.svg){width=100%}

```c
      double t0 = now();
      sink += lap(ringA);
      acc += now() - t0;
```
:::

工作集 16 KiB 时，独占处理器每次访问 2.29 纳秒，被对面切走一次之后 5.52 纳秒，正好是本机一级与二级缓存的延迟。

## 三种线程模型

<!-- 大纲 用户级线程与线程模型 -->

![](fig/models.svg){width=96%}

多对一最快而内核只看得见一条，实测一次阻塞的 `read` 让另外三条执行流在 300 毫秒里推进 0 次，换成一对一则推进了一亿四千多万次。多对多靠调度器激活的四种上调通知补上这个缺口。

## Linux 只有任务，共享什么由标志决定

::: 上下
![](fig/clone.svg){width=66%}

```c
  if (!strcmp(kind, "thread"))               /* 创建一条线程至少要共享这几样 */
    flags = CLONE_VM | CLONE_FS | CLONE_FILES | CLONE_SIGHAND | CLONE_THREAD | CLONE_SYSVSEM;
  else if (!strcmp(kind, "vm")) flags = CLONE_VM | SIGCHLD;
```
:::

实测给全这一组时 `getpid` 相同而 `gettid` 不同，`/proc/self/task` 下出现两项；只给 `CLONE_VM` 时地址空间仍共享而描述符表不共享；什么也不给就退化成 `fork`。

## 线程多到一定程度，吞吐反而下降

![](fig/knee.svg){width=58%}

拐点落在逻辑处理器的个数上，十六条线程的总吞吐比四条时低 55%，而每轮切换次数涨了三十多倍。栈也要算账：500 条默认栈的线程占掉 4 GiB 地址空间，换成 64 KiB 的栈只占 34 MiB。
