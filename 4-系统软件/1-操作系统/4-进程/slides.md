# 进程

## 一份地址空间加一套内核里的记账

<!-- 大纲 进程抽象与观察 -->

::: 上下
![](fig/proc.svg){width=74%}

```c
  printf("状态 %s，线程数 %s，常驻内存 %ld KiB，地址空间 %ld KiB\n", state, threads,
         field(me, "status", "VmRSS:"), field(me, "status", "VmSize:"));
```
:::

`/proc` 下的每一项都是内核那个结构体的某个字段。实测同一个程序跑两份，各自常驻 1700 KiB 上下，按份额摊却只有 150 KiB，代码与只读数据在物理内存里只有一份。

## fork 一次调用两次返回

<!-- 大纲 创建、加载与终止 -->

::: {.并排 left=58%}
![](fig/fork.svg){width=100%}

```c
  pid_t r = fork();
  if (r < 0) return 1;
  global++;
```
:::

父进程拿到子进程号，子进程拿到 0，两边的 `global` 都从 1 变成 2 而地址完全相同。`fork` 之前打开的描述符指向同一个打开文件描述，所以偏移量只有一个。

## 写时复制：付账的是页表不是数据

::: 上下
![](fig/cow.svg){width=70%}

```c
  if (nohuge) madvise(buf, n, MADV_NOHUGEPAGE);
  for (long i = 0; i < n; i += 4096) buf[i] = 1;
```
:::

占 512 MiB 的进程 `fork` 一次 0.72 毫秒。把同一块内存排除在透明大页之外，页表项从 256 个变成 131072 个，耗时涨到 14.6 毫秒。

## execve 换掉程序而留下记账

::: 上下
![](fig/exec.svg){width=82%}

```c
  char *av[] = { path, (char *)"after", NULL };
  execve(path, av, environ);
```
:::

实测进程号、父进程号、工作目录与普通描述符都活了下来，带 `O_CLOEXEC` 的描述符被关掉，被捕获的信号回到默认，而被忽略的信号按 POSIX.1 保持不变。

## 退出状态、僵尸与孤儿

::: 上下
![](fig/wait.svg){width=78%}

```c
  if (WIFEXITED(st)) printf("，正常退出，退出码 %d", WEXITSTATUS(st));
  if (WIFSIGNALED(st)) printf("，被 %d 号信号终止，core %d", WTERMSIG(st), WCOREDUMP(st) ? 1 : 0);
```
:::

`WEXITSTATUS` 只取最低八位，所以 `_exit(258)` 变成 2。不回收的子进程停在 `Z` 状态占着进程表的一格；父进程先死，孤儿就被 1 号进程收养。

## 小 shell：fork、execve、wait 加重定向

<!-- 大纲 把三件事串成一个 shell -->

::: 上下
![](fig/shell.svg){width=82%}

```c
static int redirect(const char *path, int flags, int target) {
  int fd = open(path, flags, 0644);
  if (fd < 0) { perror(path); return -1; }
  if (fd != target) { dup2(fd, target); close(fd); }
  return 0;
}
```
:::

重定向全部发生在 `fork` 之后、`execve` 之前的那个窗口里，父进程的描述符表一个字节也没有动，被启动的命令因此完全不必懂重定向。

## 管道的容量、阻塞与关闭规则

::: 上下
![](fig/pipe.svg){width=80%}

```c
  fcntl(p[1], F_SETFL, O_NONBLOCK);
  long written = 0;
  char c = 'x';
  while (write(p[1], &c, 1) == 1) written++;
```
:::

实测容量 65536 字节，灌满之后 `errno` 是 `EAGAIN`；写端被晾着时自己停下来，读端一开始读它立刻跑完。写端的每一份副本都关掉，读端才看得到文件结束。

## shell 里的流水线

::: 上下
![](fig/pipeline.svg){width=84%}

```c
    kid[i] = fork();
    if (kid[i] == 0) {
      if (prev >= 0) { dup2(prev, 0); close(prev); }
      if (p[1] >= 0) { close(p[0]); dup2(p[1], 1); close(p[1]); }
```
:::

一行按 `|` 切成几段，相邻两段之间先 `pipe` 出一对描述符再 `fork`。实测 `cat t.txt | grep 7 | wc -l` 在 1 到 100 上输出 19。

## 不复制也能创建进程

<!-- 大纲 创建方式的代价 -->

![](fig/spawn.svg){width=78%}

进程从 1 MiB 涨到 1 GiB，`fork` 加 `execve` 从 1.0 毫秒涨到 2.1 毫秒，而 `vfork` 与 `posix_spawn` 都稳在 0.78 毫秒。多线程程序 `fork` 之后，子进程在 `execve` 之前只能调用异步信号安全的函数。
