# 信号与作业控制

## 默认动作分四类，退出状态是 128 加信号号

<!-- 大纲 信号机制 -->

::: 上下
![](fig/deliver.svg){width=96%}

```c
  else if (WIFSIGNALED(st))
    printf("%-6s signaled=%d(%s) core=%d shell=%d\n", name, WTERMSIG(st),
           sigabbrev_np(WTERMSIG(st)), WCOREDUMP(st) != 0, 128 + WTERMSIG(st));
```
:::

实测除零得 8 号 SIGFPE、访问未映射地址得 11 号 SIGSEGV、非法指令得 4 号 SIGILL，三者都转储。转储要先把默认为 0 的 `RLIMIT_CORE` 调大才看得见。

## 内核在用户栈上造一个信号帧

::: 上下
![](fig/frame.svg){width=84%}

```c
static void install(int sig, int flags) {
  struct sigaction sa;
  memset(&sa, 0, sizeof sa);
  sa.sa_handler = handler;
  sigemptyset(&sa.sa_mask);
  sa.sa_flags = flags;
  if (sigaction(sig, &sa, NULL) < 0) { perror("sigaction"); exit(1); }
}
```
:::

实测处理函数的局部变量就在主流程的局部变量下方 2000 字节处，中间那一段正是信号帧；加上 `SA_ONSTACK` 才换到备用信号栈上去。

## 同一种标准信号不排队

::: 上下
![](fig/lost.svg){width=78%}

```c
  sigprocmask(SIG_BLOCK, &mask, &prev);
  runs = 0;
  for (int k = 0; k < 5; k++) raise(SIGUSR1);
  sigset_t pend;
  sigpending(&pend);
  int pending_now = sigismember(&pend, SIGUSR1);
  sigprocmask(SIG_SETMASK, &prev, NULL);
```
:::

实测送五次只送达一次。一个待处理位只能表示“这种事至少发生过一次”，所以处理函数每次被叫醒都要把已经发生的事一次收干净。

## 处理函数调不可重入的函数

::: 上下
![](fig/unsafe.svg){width=74%}

```c
  for (char *t = strtok(text, " "); t; t = strtok(NULL, " ")) {
    printf("%s", t);
    if (!strcmp(t, "a")) raise(SIGUSR1);
  }
```
:::

处理函数把 libc 里那份静态游标挪走，主流程五个词只拿到一个。`signal-safety(7)` 列出 191 个可以在处理函数里调用的函数，`printf` 与 `strtok` 都不在其中。

## 被信号打断的系统调用

```c
static void after(double sec) {                // sec 秒之后送来一个 SIGALRM
  struct itimerval it = { { 0, 0 }, { (time_t)sec, (suseconds_t)((sec - (int)sec) * 1e6) } };
  setitimer(ITIMER_REAL, &it, NULL);
}
```

| 被打断的调用 | 标志 | 实测结果 |
|---|---|---|
| 读空管道 | 无 | 0.10 秒返回 $-1$，`errno` 为 `EINTR` |
| 读空管道 | `SA_RESTART` | 内核自动重发，0.40 秒读到数据 |
| `nanosleep` | `SA_RESTART` | 仍是 `EINTR`，剩余 0.40 秒写回参数 |

`SA_RESTART` 只对 `signal(7)` 第一张清单上的接口有效，`pause`、`sigsuspend`、`nanosleep`、`poll` 与 `select` 一族从不重启。

## 共享变量的两种坏法

<!-- 大纲 信号的竞争与同步等待 -->

::: 上下
![](fig/flag.svg){width=92%}

```c
    if (guard) sigprocmask(SIG_BLOCK, &mask, &prev);
    count += 1;
    kill(getpid(), SIGUSR1);
    total += 10;
    if (guard) sigprocmask(SIG_SETMASK, &prev, NULL);
```
:::

裸标志在 `-O2` 下被提到寄存器里，主循环压成一条自跳转，只有 `volatile sig_atomic_t` 能用；一对变量不加屏蔽时处理函数读到 $(1, 0)$，加了屏蔽读到 $(1, 10)$。

## 屏蔽与挂起之间的那个窗口

::: {.并排 left=52%}
![](fig/wait.svg){width=100%}

```c
    if (!strcmp(mode, "pause")) {
      sigprocmask(SIG_SETMASK, &prev, NULL);
      pause();
    } else {
      while (!got) sigsuspend(&prev);
    }
```
:::

实测 `pause` 那一支标志已经置上却仍睡满一秒，`sigsuspend` 立刻返回。它把解除屏蔽与挂起做成一次系统调用，中间插不进信号送达。

## 把信号变成一个可读的描述符

::: 上下
```c
    sigprocmask(SIG_BLOCK, &mask, NULL);       // 必须先屏蔽，否则默认动作先一步生效
    int sfd = signalfd(-1, &mask, SFD_CLOEXEC);
```

```
step4 sigwait sig=10 wall=0.20 cpu=0.00
step4 fdloop signal=10 from=1878020 at=0.20
step4 fdloop byte=z at=0.40
```
:::

先屏蔽再用 `sigwait` 同步取走，信号就在主流程里处理，不再受安全函数表的约束。`signalfd` 更进一步，让一个 `poll` 同时等信号和管道数据，这是现代程序偏好的办法。

## 信号送给一个进程组，终端只认前台那一组

<!-- 大纲 Shell与作业控制 -->

::: 上下
![](fig/group.svg){width=74%}

```c
    pid_t bg = fork();                         // 后台进程组，它会去读终端
    if (bg == 0) {
      setpgid(0, 0);
      char buf[8];
      ssize_t n = read(0, buf, 1);             // 后台读终端：默认会被 SIGTTIN 停住
      _exit(n == 1 ? 0 : 3);
    }
    setpgid(bg, bg);
    tcsetpgrp(s, fg);                          // 把终端交给前台那一组
```
:::

在伪终端上写一个 `0x03` 之后，实测前台进程被 2 号信号终止，后台进程被 21 号 SIGTTIN 停住。

## 启动一个前台作业要走的七步

::: 上下
![](fig/job.svg){width=56%}

```c
    sigprocmask(SIG_BLOCK, &chld, &prev);
    pid_t pid = fork();
    if (pid == 0) {
      setpgid(0, 0);
      if (!bg) tcsetpgrp(shell_tty, getpid());
      if (!inherit) {
        install(SIGINT, SIG_DFL);
        install(SIGTSTP, SIG_DFL);
        install(SIGTTIN, SIG_DFL);
        install(SIGTTOU, SIG_DFL);
      }
      install(SIGCHLD, SIG_DFL);
      sigprocmask(SIG_SETMASK, &prev, NULL);
      execvp(argv[0], argv);
```
:::

`fork` 前屏蔽 SIGCHLD 挡住登记与回收的竞争；`execve` 只重置已捕获的处置方式，被 shell 忽略掉的那几种孩子必须自己恢复，否则作业按不停也按不断。

## 小 shell 的实测会话

```
jsh$ sleep 60 &
jsh: started 1 pgid=1881181 bg fgpgrp=1881174        后台作业，终端仍在 shell 手里
jsh$ fg 1
jsh: fg job 1 pgid=1881181 fgpgrp=1881181
^Z[1] stopped sig=20                                 Ctrl-Z 停住的是作业，不是 shell
jsh$ bg 1
[1] continued
jsh$ ^Cfg 1                                          前台没有作业时按 Ctrl-C，shell 无动于衷
^C[1] killed sig=2                                   这次 Ctrl-C 打中的是前台作业
jsh$ cat &
jsh$ [1] stopped sig=21                              后台的 cat 去读终端，被 SIGTTIN 停下
```

`fgpgrp` 由 `tcgetpgrp` 当场读出，它在作业和 shell 之间来回切换，这就是“把作业调到前台”在内核里的全部含义。整段会话由测试脚本在伪终端里驱动，不依赖交互。
