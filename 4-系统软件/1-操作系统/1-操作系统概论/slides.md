# 操作系统概论

## 一个程序就是一台状态机

<!-- 大纲 把操作系统一样样拿走 -->

::: 上下
![](fig/alone.svg){width=64%}

```c
    if (f->n == 1) { move(f->from, f->to); top--; continue; }
    switch (f->pc++) {
      case 0: push(f->n - 1, f->from, f->via, f->to); break;
      case 1: move(f->from, f->to); break;
      case 2: push(f->n - 1, f->via, f->to, f->from); break;
      default: top--;
    }
```
:::

状态是栈帧的列表加全局变量，迁移是执行栈顶的那条语句。这台机器能算，却不能同时跑两个程序，也挡不住别人改坏它的数据。

## 一个核上的两个程序都在推进

::: 上下
![](fig/mux.svg){width=88%}

```c
    volatile long c = 0;
    double start = now();
    while (now() - start < secs)
      for (int k = 0; k < 10000; k++) c++;
```
:::

两个死循环计数的进程绑在同一个核上跑两秒，计数都在涨，处理器时间却各只有 0.94 秒。它们是轮流跑的，平均每三毫秒被时钟中断抢走一次。

## 同一个地址，两个不同的值

::: {.并排 left=58%}
![](fig/isolate.svg){width=100%}

```c
  if (fork() == 0) { *(char *)0x1000 = 1; _exit(0); }
```
:::

两个独立启动的进程在 `0x404094` 上各看各的值，可见每个进程有一整套属于自己的地址。写没有映射的地址、执行 `cli`、打开 `/dev/mem` 都被挡了回去。

## 同一组读写接口落在四类对象上

::: 上下
![](fig/objects.svg){width=82%}

```c
static int echo(int wfd, int rfd, const char *msg) {
  char buf[64];
  if (write(wfd, msg, strlen(msg)) < 0) return -1;
  if (wfd == rfd) lseek(rfd, 0, SEEK_SET);
  ssize_t r = read(rfd, buf, sizeof buf - 1);
  if (r < 0) return -1;
  buf[r] = 0;
  return strcmp(buf, msg) == 0 ? (int)r : -2;
}
```
:::

文件、管道、套接字、终端都把那五个字节原样交了回来。抽象也有缝，`lseek` 在管道上返回 $-1$ 并把 `errno` 置成 29。

## 数一数一个程序用了多少系统调用

<!-- 大纲 接口的演化与 UNIX 谱系 -->

::: {.并排 left=46%}
![](fig/grow.svg){width=100%}

```c
    if (!(WIFSTOPPED(st) && WSTOPSIG(st) == (SIGTRAP | 0x80))) continue;
    if (entering) {
      long nr = ptrace(PTRACE_PEEKUSER, kid, sizeof(long) * ORIG_RAX, 0);
      if (nr >= 0 && nr < MAXN) cnt[nr]++;
      total++;
    }
    entering = !entering;
```
:::

算了一百万步汉诺塔的程序一共 35 次系统调用，其中只有一次 `write`。这组接口从第一版 UNIX 的 34 个入口长到今天的 375 个号，而且只增不减。

## UNIX 的谱系

![](fig/lineage.svg){width=100%}

`fork` 与 `exec` 分家，是因为加一个复制当前进程的调用只要 27 行汇编，合成一个反而更麻烦；这个偶然的分家让重定向与管道只需要 shell 知道。把这些系统连在一起的不是代码而是 POSIX。

## 内核里放多少

<!-- 大纲 内核结构与设计原则 -->

![](fig/kernels.svg){width=100%}

宏内核把全部服务编译进一个程序，本机实测 53 个模块、166944 个内核符号共用一个地址空间。微内核只留地址空间、线程与消息，别的都做成用户态进程，一次 `exec` 于是变成好几轮消息。

## 每道边界都要按周期付账

::: 上下
![](fig/cost.svg){width=76%}

```c
    t = now();
    for (long i = 0; i < n; i++) {
      if (write(self[1], &b, 1) != 1 || read(self[0], &b, 1) != 1) return 1;
    }
    one = best(one, now() - t, n);
```
:::

函数调用 1.5 纳秒，系统调用 862 纳秒，上下文切换 1.6 微秒。1997 年的奔腾上一次系统调用才 223 个周期，本机是一千九百个，边界反而变贵了。

## 换一个数，分配就变了

![](fig/policy.svg){width=100%}

中断与上下文切换是机制，权重是策略。把一个进程的 `nice` 改成 5，两边的处理器时间变成 1.337 秒比 0.439 秒，正是权重表上 1024 比 335，而内核一行代码都没有改。
