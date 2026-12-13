# 信号与作业控制

一个程序总会被打扰：它可能自己犯了错，除以零或者摸到一个没有映射的地址；可能有人按了 Ctrl-C；可能它自己设的闹钟响了，也可能它的某个孩子结束了。这些事都发生在程序的控制流之外，程序又必须对它们作出反应。Unix 用同一样东西表示它们，叫**信号**（signal）：一条只有编号、没有内容的小消息，由内核放进目标进程的上下文里，在它下次返回用户态时生效。

本小节沿着一条线索走：一个会被打扰的程序一步步学会正确地应对打扰，最后长成一个 shell 的作业控制。读完它，你应当能写出不会丢信号、不会坏掉数据、不会在处理函数里死锁的代码，并说得清作业控制靠内核的哪几样机制撑着。信号的语义条文很细，凭印象记容易记反，所以下面每一条能测的都在本机测过：Debian GNU/Linux 13，内核 6.12.117，glibc 2.41，gcc 14.2.0；代码在 `code/` 下，`s0.c` 到 `s6.c` 各是一步。

## 一个正在跑的程序被打扰时发生什么

内核在每个进程的上下文里存两个位向量（bit vector）。**待处理**（pending）每送来一种信号就把对应的位置成 1，**屏蔽字**（signal mask）标出哪几种暂时不许送达。每次要返回用户态时，内核算一下待处理里有哪些没被屏蔽，有的话就先让进程对它作出反应。

![信号从产生到送达走的那条路。蓝色是内核那一段，三类来源汇进同一组位向量，送达时按当前的处置方式决定做什么。](fig/deliver.svg){width=100%}

一个信号的**处置方式**（disposition）没被改过时，内核按默认动作办。`signal(7)` 把默认动作分成五个记号：Term 终止进程，Core 终止并且把内存映像转储成一个 core 文件，Ign 直接丢掉，Stop 把进程停住，Cont 把停住的进程放回去跑。`s0.c` 让一串子进程各挨一种信号，父进程取回它们的结局：

```c
static void report(const char *name, int st) {
  if (WIFEXITED(st))
    printf("%-6s exited=%d shell=%d\n", name, WEXITSTATUS(st), WEXITSTATUS(st));
  else if (WIFSIGNALED(st))
    printf("%-6s signaled=%d(%s) core=%d shell=%d\n", name, WTERMSIG(st),
           sigabbrev_np(WTERMSIG(st)), WCOREDUMP(st) != 0, 128 + WTERMSIG(st));
  else if (WIFSTOPPED(st))
    printf("%-6s stopped=%d(%s)\n", name, WSTOPSIG(st), sigabbrev_np(WSTOPSIG(st)));
  else if (WIFCONTINUED(st))
    printf("%-6s continued\n", name);
}
```

下表是实测结果。最后一列是 shell 看到的退出状态，被信号终止时等于 128 加信号号，编码的来历在“进程”小节里讲过。

| 实验 | 做了什么 | 收到的信号 | 默认动作 | 退出状态 |
|---|---|---|---|---|
| term | `raise(SIGTERM)` | 15 SIGTERM | 终止 | 143 |
| core | `raise(SIGQUIT)` | 3 SIGQUIT | 终止并转储 | 131 |
| ign | `raise(SIGCHLD)` 与 `raise(SIGURG)` | 17、23 | 忽略 | 0 |
| fpe | 整数除以零 | 8 SIGFPE | 终止并转储 | 136 |
| segv | 写地址 `0x10` | 11 SIGSEGV | 终止并转储 | 139 |
| ill | 执行 `ud2` | 4 SIGILL | 终止并转储 | 132 |
| pipe | 往没有读端的管道里写 | 13 SIGPIPE | 终止 | 141 |
| stop | `raise(SIGSTOP)` | 19 SIGSTOP | 暂停 | 由 SIGCONT 放回去跑 |

有两处容易忽略。转储要靠 `RLIMIT_CORE` 放行，本机默认值是 0，不先调大就分不开 Term 与 Core；暂停和继续这两类状态变化，父进程只有在 `waitpid` 里写上 `WUNTRACED` 和 `WCONTINUED` 才看得见。

表里的中间四行说明了硬件异常怎样变成信号：处理器发现除数为零、地址不可访问或者操作码不认识就陷入内核（机制见“陷入与系统调用”小节），内核查明是用户程序自己犯的错，于是给它送一个信号。这层对应关系并不规整，`signal(7)` 在 BUGS 一节里直说，哪一种异常引发哪一种信号没写进文档，也不总是讲得通。

把 SIGSEGV 忽略掉能让越界访问无事发生吗？实测不能：`ignsegv` 实验先把它设成 `SIG_IGN` 再去写地址 `0x10`，子进程照样被 11 号信号终止并留下 core——这条指令怎么都执行不下去，真把信号丢掉，返回用户态之后还会再错一次。另有两种信号连碰都碰不得：实测 `sigaction(SIGKILL, …)` 与 `sigaction(SIGSTOP, …)` 都返回 $-1$ 并把 `errno` 设成 22（`EINVAL`），把它们加进屏蔽字再读回来也不在里面。

本机的 `NSIG` 是 65，1 到 31 是**标准信号**（standard signal），32 到 64 是**实时信号**（real-time signal），`SIGRTMIN` 是 34 而非 32，因为 glibc 的线程库留用了两个。两类最要紧的区别是排不排队。

## 把打扰接过来自己处理

接管一种信号要用 `sigaction`。老接口 `signal` 的语义在各个 Unix 并不一致：有的在信号被捕获之后恢复成默认处置，有的执行处理函数时不屏蔽同种信号，有的让被打断的系统调用返回失败。`sigaction` 把这些选择摊开成明确的标志位：

```c
static void install(int sig, int flags) {
  struct sigaction sa;
  memset(&sa, 0, sizeof sa);
  sa.sa_handler = handler;
  sigemptyset(&sa.sa_mask);                    // 除了本信号之外不额外屏蔽别的
  sa.sa_flags = flags;
  if (sigaction(sig, &sa, NULL) < 0) { perror("sigaction"); exit(1); }
}
```

一个信号要执行处理函数时，内核按 `signal(7)` 写明的次序做五件事：把这一位从待处理里清掉，把 `sa_mask` 里的信号连同这一种加进屏蔽字；把被打断那条指令的地址、全部寄存器、原来的屏蔽字打包成一个**信号帧**（signal frame）压在用户栈上；把程序计数器指向处理函数，返回地址设成一小段叫**信号跳板**（signal trampoline）的用户态代码；处理函数返回后跳板调 `sigreturn`；内核按信号帧还原现场。

![内核把处理函数插进用户程序的五步。蓝色是这一次打扰新造出来的东西，它们全部放在用户自己的栈上。](fig/frame.svg){width=100%}

最值得记住的是，整个过程没有在内核里留下任何“正在处理函数里”的记号，信号帧就摆在用户栈上，嵌套能嵌多深只受栈大小限制。`s1.c` 把它量了出来：处理函数里一个局部变量的地址比 `main` 里那个低 2000 字节，中间正是信号帧。换一块栈要用 `sigaltstack` 加上 `SA_ONSTACK`，实测改过之后局部变量就落进那块 64 KiB 的备用栈里，只有处理栈溢出引发的 SIGSEGV 时非这么做不可。返回之后主流程接着走也验过：`raise` 的下一行是 `i++`，跑完之后 `i` 确实变成了 1。

处理期间同种信号默认被屏蔽着，处理函数里读一次屏蔽字就能看到，实测 `blocked_self=1`，于是一个 SIGINT 处理函数不会被另一个 SIGINT 打断。想要相反的行为得加 `SA_NODEFER`，想连带挡住别的信号就填进 `sa_mask`。

真正要小心的是另一条：**同一种标准信号不排队**。按 `signal(7)`，多个实例在屏蔽期间产生时只有一个被记成待处理，解除屏蔽时也只送达一次。`s1.c` 用一个会丢信号的实验测了出来：

```c
  sigprocmask(SIG_BLOCK, &mask, &prev);        // 屏蔽起来，然后连送五次
  runs = 0;
  for (int k = 0; k < 5; k++) raise(SIGUSR1);
  sigset_t pend;
  sigpending(&pend);
  int pending_now = sigismember(&pend, SIGUSR1);
  sigprocmask(SIG_SETMASK, &prev, NULL);       // 解除屏蔽，积压的信号在这一刻送达
```

![屏蔽期间连送五次，内核只在同一位上点亮一次，解除屏蔽之后处理函数只执行一次。](fig/lost.svg){width=100%}

实测送五次、解除屏蔽前 `sigpending` 报告有一个待处理、处理函数执行一次。信号不是消息队列，一个待处理位只能表示“这种事至少发生过一次”，靠数处理函数被调了几次来统计有多少个孩子退出一定会少算；正确的做法是每次被叫醒都把已发生的事一次收干净。实时信号能排队，代价是 Unix 原有的事件都绑死在标准信号上。

到达的时机也分两类。硬件异常引发的是**线程定向**（thread-directed）信号，由犯事的那条指令当场触发；`kill` 发出的、终端产生的、定时器到期的是**进程定向**（process-directed）信号，内核只把位点亮，真正送达要等目标进程下次返回用户态，而且会落到任意一个没屏蔽它的线程上，见“线程与上下文切换”小节。

## 处理函数里能调用什么

处理函数和主程序跑在同一个线程里，共用同一份全局数据，而它插进来的时刻完全不受控制。`s2.c` 的第一个实验让处理函数调一次 `strtok`：主流程正在遍历 `"a b c d e"`，拿到第一个词之后挨了一下打扰，处理函数拿 `"X Y"` 也遍历了一遍：

```c
  char text[] = "a b c d e";
  install(SIGUSR1, unsafe_strtok, 0);
  printf("step2 tokens=");
  for (char *t = strtok(text, " "); t; t = strtok(NULL, " ")) {
    printf("%s", t);
    if (!strcmp(t, "a")) raise(SIGUSR1);       // 第一个词之后挨一下打扰
  }
```

实测输出是 `step2 tokens=a`，五个词只拿到一个。`strtok` 把“下一个词从哪儿开始”记在库自己保存的一份状态里，整个程序共用它，处理函数把这份游标挪到了 `"X Y"` 的末尾。这种函数叫**不可重入**（non-reentrant）的：它依赖跨调用保存的状态，第二次调用进来时第一次还没结束，状态就乱了。

![处理函数调不可重入的函数会怎样。左边是一份静态游标被两个流程争用，右边是 stdio 的缓冲与处理函数的裸写抢同一个描述符。](fig/unsafe.svg){width=100%}

第二个实验更日常。主流程 `printf("[main]")` 之后挨一下打扰，处理函数用 `write` 往描述符 1 上写 `[handler]`，实测 `[handler]` 出现在 `[main]` 前面，因为它绕过了 stdio 的缓冲。真正危险的还不是顺序乱掉：glibc 的 `printf` 动缓冲区之前要先锁住这个流，主程序已经持有这把锁时处理函数再去拿同一把，就在同一个线程里把自己锁死了。

危险的时刻不可预测，这件事靠“小心一点”解决不了。POSIX 的办法是明文划一个集合：一个函数被称为**可异步信号安全**（async-signal-safe）的，要么因为可重入，要么因为它相对信号是原子的。本机的 `signal-safety(7)` 列出了这个集合，数下来 191 个条目，绝大多数是系统调用。`write`、`_exit`、`waitpid`、`kill`、`sigaction`、`sigprocmask` 和一组 `str` 开头的函数在表里；`printf`、`malloc`、`exit` 和 `strtok` 不在，而 `strtok_r` 在，差别正是那份静态游标。

把输出限制成只能用 `write`，就得自己把数字转成字符串，`s6.c` 用的是这一套：

```c
static void out(const char *s) { ssize_t r = write(STDOUT_FILENO, s, strlen(s)); (void)r; }
static void outn(long v) {
  char b[24];
  int i = (int)sizeof b;
  int neg = v < 0;
  unsigned long u = neg ? (unsigned long)(-v) : (unsigned long)v;
  b[--i] = '\0';
  do { b[--i] = (char)('0' + u % 10); u /= 10; } while (u);
  if (neg) b[--i] = '-';
  out(b + i);
}
```

每个处理函数还得照顾 `errno`：里面只要调一次系统调用就可能把它改掉，规矩是进门存一份、出门还回去。`errno` 是每线程一份以及 `setjmp` 与 `longjmp` 跳回去之后哪些局部变量还可信，已经在“C 语义、标准库与运行时环境”小节里实测过，这里只借用结论：处理函数里用 `siglongjmp` 跳出去可以，但被跨越的栈帧不做清理，而且若当时正打断在一个不安全的函数中间，后面再调不安全的函数就是未定义行为。

接管信号还会改变一件看似无关的事：阻塞中的系统调用被打断了怎么办。`s2.c` 做了三组实验，被打断的时刻都是 0.1 秒：

| 实验 | 处理函数的标志 | 结果 |
|---|---|---|
| 读空管道 | 不带 `SA_RESTART` | 0.10 秒时返回 $-1$，`errno` 是 4（`EINTR`） |
| 读空管道 | 带 `SA_RESTART` | 被打断后内核自动重发，0.40 秒等到数据，返回 1 |
| `nanosleep` 500 毫秒 | 带 `SA_RESTART` | 0.10 秒时仍返回 $-1$ 和 `EINTR`，剩余 0.40 秒写回参数 |

`signal(7)` 把规则列成两张清单。第一张是带 `SA_RESTART` 就会自动重启的接口，包括慢设备上的 `read` 和 `write`、`wait` 一族、多数套接字调用和文件锁；本地磁盘按这张清单不算慢设备，磁盘上的读写根本不会被信号打断。第二张是不管带不带 `SA_RESTART` 都一定返回 `EINTR` 的，`pause`、`sigsuspend`、`nanosleep` 一族、`poll` 与 `select` 一族都在里面。凡是会阻塞的调用都该把 `EINTR` 当成正常返回处理一次。

## 处理函数与主程序共享的那几个变量

处理函数既然不能干正事，就只能改一个标志让主程序去干。于是两者之间有了共享变量，也就有了竞争。

`s3.c` 的第一个实验只有两行要紧的代码：处理函数把一个 `int` 置成 1，主循环等它变成 1，信号在循环跑起来 0.2 秒之后才送到。实测 `-O0` 下主循环正常退出，`-O1` 和 `-O2` 下它永远出不来。把两个优化级别的汇编摆在一起，原因一眼就能看出来：

```
# -O0，循环体里每轮都重新读一次
    cmpl    $0, plain_flag(%rip)
    jne     .L30
# -O2，读一次就够了，循环体里只剩一条无条件跳转
    cmpl    $0, plain_flag(%rip)
.L17:
    jmp     .L17
```

编译器的推理没有错：按 C 的抽象机，这个循环里没有任何东西会改变 `plain_flag`，于是它被读进寄存器，整个循环最后压成一条自跳转。编译器不知道还有一条控制流会从旁边插进来改它。

![两种坏法。左边是裸标志被提到寄存器里，右边是一对必须同时更新的变量被处理函数看到中间状态。](fig/flag.svg){width=100%}

C11 第 7.14.1.1 条第 5 款为这种场合规定了一个专门的类型：当信号不是由 `abort` 或 `raise` 引发时，处理函数如果访问任何具有静态存储期或线程存储期、又不是无锁原子对象的对象，行为就是未定义的，唯一的例外是给一个声明为 `volatile sig_atomic_t` 的对象赋值。实测它在本机占 4 个字节，换过去之后三个优化级别都正常退出。

`volatile` 不等于原子，两者的区别在“C 语义、标准库与运行时环境”小节里讲过，这里只用那条结论。在单线程加信号这个场合它之所以够用，是因为处理函数和主程序本来就跑在同一个核上，缺的只是“别被编译器缓存”和“一次赋值不被拆成几步看见”。换成多个线程同时写就不够了，那时要用 `_Atomic` 或者锁，内存序见“并行与加速”节。

但凡处理函数要读的数据结构不止一个字段，就得防着它看见中间状态。`s3.c` 的第二个实验维护一对变量，不变式是 `total` 恒等于 `count` 的十倍，打扰落在两条赋值语句之间：

```c
    if (guard) sigprocmask(SIG_BLOCK, &mask, &prev);   // 临界区内先把它挡在门外
    count += 1;
    kill(getpid(), SIGUSR1);                   // 打扰正好落在两条赋值语句之间
    total += 10;
    if (guard) sigprocmask(SIG_SETMASK, &prev, NULL);  // 出了临界区再放它进来
```

实测不加保护时处理函数读到 $(1, 0)$，不变式被破坏；屏蔽起来之后它读到的是 $(1, 10)$——信号没被挡掉，只是推迟到数据重新一致之后才送达。屏蔽的那一小段要尽量短，因为屏蔽期间送来的同种信号只会留下一个。

这几条收成一份检查表。处理函数尽量简单，最好只置一个标志就返回；只调安全的函数；进门存 `errno`、出门还回去；碰共享数据结构前先屏蔽相关信号；标志声明成 `volatile sig_atomic_t` 并且只整存整取。

## 正确地等一个信号

主程序得在某处等那个标志变成 1，而这个“等”是信号编程里最容易写错的一处。`s4.c` 把同一个任务用六种写法各实现一遍，量出每种等了多久、耗掉多少处理器时间。

![六种等法的墙上时间与处理器时间。浅色是等待的总时长，深色是其中真正烧掉的处理器时间。](fig/wait.svg){width=68%}

最直白的是忙等，`while (!got) ;`，实测 0.20 秒等到，墙上时间和处理器时间都是 0.20 秒，整段等待里一个核一直满载。第二种是睡一会儿再查一次，`while (!got) sleep(1);`，实测墙上时间同样 0.20 秒而处理器时间是 0。这和讲义上常见的“安全但太慢、最坏要等一秒”说法不一样：`sleep` 被打断之后不会重启，处理函数一跑完它就提前返回了。真正慢的是不用信号、定期查一次状态，`s4.c` 的 `pollpid` 模式轮询一个 0.2 秒后退出的子进程，中间 `sleep(1)`，实测 1.00 秒。

第三种试图既不烧处理器也不迟到，于是想到 `pause`，但它有一个致命的缝。按上一步的规矩，主程序检查标志之前应当先屏蔽信号，检查完再解除屏蔽、然后挂起；后两步是两条独立的语句，信号完全可能落在中间：处理函数在解除屏蔽那一瞬间就跑完了，标志也置上了，可随后那条 `pause` 还是挂起来等下一个信号。`s4.c` 把这个窗口做成了必然事件：

```c
    if (!strcmp(mode, "pause")) {
      sigprocmask(SIG_SETMASK, &prev, NULL);   // 解除屏蔽，处理函数在这一行里就跑完了
      pause();                                 // 再等的是下一个信号，前一个已经错过
    } else {
      while (!got) sigsuspend(&prev);          // 解除屏蔽和挂起之间没有缝
    }
```

实测 `pause` 那一支报告标志已经是 1，却还是睡到一秒后的兜底闹钟才醒；`sigsuspend` 那一支立刻返回，墙上时间 0.00 秒。它做的事和“换上新屏蔽字、挂起、再换回旧屏蔽字”一样，区别在于它是一次系统调用，内核保证这三件事之间不会插进信号送达。它仍要写在循环里，因为唤醒它的可能是别的信号。

第五种索性不装处理函数：先把关心的信号屏蔽起来，再在主流程里用 `sigwait` 取走：

```c
  if (!strcmp(mode, "sigwait")) {
    sigprocmask(SIG_BLOCK, &mask, NULL);       // 不装处理函数，信号只在这里取走
    sender(0.2, SIGUSR1);
    t0 = wall(), c0 = cpu();
    int sig = 0;
    if (sigwait(&mask, &sig)) return 1;
```

实测 0.20 秒拿到 10 号信号，处理器时间 0。这种写法把前面两步的麻烦全消掉了：信号在主流程里处理，不再受安全函数那张表的约束，也不再有共享变量的竞争。代价是程序必须有一处愿意停下来等信号的地方，而且屏蔽字会被 `fork` 出来的孩子继承，孩子里要记得解除。

最后一种把信号变成一个普通的文件描述符。Linux 的 `signalfd` 返回一个描述符，读它就读到一条条已送达的信号信息，而它同时可以交给 `poll` 或者 `epoll`：

```c
    sigprocmask(SIG_BLOCK, &mask, NULL);       // 必须先屏蔽，否则默认动作先一步生效
    int sfd = signalfd(-1, &mask, SFD_CLOEXEC);
```

实测一个 `poll` 同时等着这个描述符和一个管道，0.20 秒时读出 10 号信号以及发送方的进程号，0.40 秒时从管道上读到那个字节。这解释了现代程序为什么偏好把信号并进事件循环：服务器本来就有一个围着 `epoll` 转的主循环，信号若还要走处理函数那条特殊通道，就得在两套并发模型之间协调。`signalfd` 是 Linux 专有的，别处的替代办法叫自管道技巧，让处理函数只往一个事先建好的非阻塞管道里写一个字节。

还剩一类信号是自己给自己定的闹钟。`alarm(n)` 让内核在 $n$ 秒之后送来一个 SIGALRM，`setitimer` 精到微秒并且可以设成周期触发，它的第二个字段是首次触发的时间，第一个是以后每次的间隔，填零就只响一次：

```c
static void after(double sec) {                // sec 秒之后送来一个 SIGALRM
  struct itimerval it = { { 0, 0 }, { (time_t)sec, (suseconds_t)((sec - (int)sec) * 1e6) } };
  setitimer(ITIMER_REAL, &it, NULL);
}
```

`ITIMER_REAL` 按墙上时间计，另两种 `ITIMER_VIRTUAL` 和 `ITIMER_PROF` 分别按用户态时间和用户态加内核态时间计，是性能剖析工具采样的办法。闹钟响了以后一切照旧，SIGALRM 和别的信号没有区别。一个进程只有一个 `ITIMER_REAL`，要管好几个到期时间就得自己维护一张排好序的表，每次只给内核设最早的那一个；需要多个独立定时器时用 `timer_create` 或者 Linux 的 `timerfd_create`。

最常见的用法留到下一步：子进程状态改变时内核给父进程送 SIGCHLD。因为信号不排队，处理函数必须用一个带 `WNOHANG` 的循环把变化的孩子一次收干净；只收一个，剩下的就留成僵尸，而 `WNOHANG` 不能省，否则最后一轮会阻塞在还活着的孩子上。

## 信号送给谁：进程组、会话与控制终端

前面一直在说一个进程怎样处理信号，现在换个角度：按一次 Ctrl-C，这个信号该送给谁？

答案靠两层分组。每个进程属于且只属于一个**进程组**（process group），组号是创建这个组的那个进程的进程号；若干个进程组又属于同一个**会话**（session），会话号同样是首进程的进程号。孩子默认继承父亲的两个号码，`setpgid` 换组，`setsid` 另起一个会话。`kill` 的第一个参数取负数时，信号送给号码为其绝对值的那个进程组的全部成员，`killpg` 是它的另一个名字。

```c
  pid_t a = fork();                            // 甲留在本进程组
  if (a == 0) spin();
  pid_t b = fork();                            // 乙自成一个进程组
  if (b == 0) { setpgid(0, 0); spin(); }
  setpgid(b, b);                               // 父子两边都调一次，谁先跑都不出错
  pid_t c = fork();                            // 丙跟着乙
  if (c == 0) { setpgid(0, b); spin(); }
  setpgid(c, b);
```

实测一次 `kill(-b, SIGTERM)` 打死了乙和丙，甲安然无恙。这里还藏着一个常犯的错误：`setpgid` 必须在父子里各调一次。只在父亲里调，孩子可能已经 `execvp` 过去了；只在孩子里调，父亲可能已经走到了依赖组号的那一步。调用是幂等的，两边都调，谁先跑结果都一样。

会话这一层是为终端准备的。一个会话最多关联一个**控制终端**（controlling terminal），这个终端记着一个号码，叫**前台进程组**（foreground process group）。终端驱动在用户按下 INTR、QUIT、SUSP 这几个字符时产生信号，而它只送给前台进程组的全部成员。本机实测 INTR 是 `0x03`，而 `ISIG` 这个开关是打开的，关掉之后这几个字符就只是普通字节。

![会话、进程组与控制终端。蓝色是终端这一侧，它只认前台进程组一个号码。](fig/group.svg){width=100%}

自动化的测试里不能依赖人坐在终端前面，办法是造一个**伪终端**（pseudo terminal）：`posix_openpt` 返回主设备的描述符，`ptsname` 给出从设备的路径，往主设备写的字节就像有人在键盘上敲的。`s5.c` 用它搭了个最小的会话：

```c
    pid_t fg = fork();                         // 前台进程组
    if (fg == 0) { setpgid(0, 0); spin(); }
    setpgid(fg, fg);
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

其中 `tcsetpgrp` 是改写终端那个号码的唯一办法，`tcgetpgrp` 读它。往主设备写一个 `0x03` 之后实测到两条结果：前台那个进程被 2 号信号终止，后台那个被 21 号信号停住。后一条不是 Ctrl-C 造成的，而是它自己去读终端造成的。POSIX 的终端访问控制规定，后台进程组的进程读控制终端时整个进程组收到 SIGTTIN，默认动作是停住；除非它忽略或者屏蔽了 SIGTTIN，那样读照常进行，又或者这个进程组是孤儿进程组，那样 `read` 返回 $-1$ 和 `EIO`。写终端的规则宽一些，由 `TOSTOP` 开关决定；但改终端参数的那几个调用，包括 `tcsetpgrp` 自己，一律按打开了 `TOSTOP` 来办，这一条下一步直接用得上。会话还管着一件事：首进程退出时内核给前台进程组送 SIGHUP，这就是关掉终端窗口以后里面跑的程序跟着一起没了的由来。终端驱动与伪终端的实现见“设备驱动与输入输出”一类的小节。

## 把这些拼成作业控制

现在可以把前面每一步的东西装进一个 shell 了。`s6.c` 只做作业控制，命令行的解析、重定向和管道在“进程”小节里讲过，不在这里重复；内置命令只有 `jobs`、`fg`、`bg` 和 `exit`，外部命令后面加 `&` 就放到后台。

![启动一个前台作业要走的七步，以及一个作业在三种状态之间的迁移。蓝色标出靠信号与终端归属实现的那几条。](fig/job.svg){width=100%}

先看它启动时做了什么：

```c
  install(SIGINT, SIG_IGN);                    // 终端上的 Ctrl-C 与 Ctrl-Z 不应打中 shell 自己
  install(SIGTSTP, SIG_IGN);
  install(SIGTTIN, SIG_IGN);
  install(SIGTTOU, SIG_IGN);                   // 自己调 tcsetpgrp 时才不会被自己停住
  install(SIGCHLD, on_chld);
  setpgid(0, 0);                               // shell 自成一个进程组，并取得终端
  shell_pgid = (int)getpgrp();
  tcsetpgrp(shell_tty, shell_pgid);
```

前四行解释了为什么在 shell 里按 Ctrl-C 不会把 shell 干掉：它和它启动的作业都在同一个终端下，只能把这两种忽略掉。忽略 SIGTTOU 还有一层用意：shell 把终端交出去之后自己就成了后台进程组，再调 `tcsetpgrp` 收回终端时会给自己送一个 SIGTTOU。

启动一个作业是最讲究的地方：

```c
    sigprocmask(SIG_BLOCK, &chld, &prev);      // 先屏蔽再 fork，孩子不会在登记之前就结束
    pid_t pid = fork();
    if (pid == 0) {
      setpgid(0, 0);                           // 孩子自成一个进程组，父子都调一次
      if (!bg) tcsetpgrp(shell_tty, getpid()); // 前台作业要拿到终端，父子都调一次
      if (!inherit) {                          // 被 shell 忽略掉的那几种必须在这里恢复默认，
        install(SIGINT, SIG_DFL);              // 因为 execve 只重置已捕获的，不重置被忽略的
        install(SIGTSTP, SIG_DFL);
        install(SIGTTIN, SIG_DFL);
        install(SIGTTOU, SIG_DFL);
      }
      install(SIGCHLD, SIG_DFL);
      sigprocmask(SIG_SETMASK, &prev, NULL);   // 屏蔽字会被继承，进新程序之前要还原
      execvp(argv[0], argv);
```

四处细节各堵一个坑。第一处是 `fork` 之前先屏蔽 SIGCHLD：不屏蔽的话，一个很快就结束的孩子可能在父亲把它登记进作业表之前就送来了 SIGCHLD，处理函数在表里找不到它，这条状态变化就丢了，而稍后父亲又把一个已经死了的作业登记进去，从此永远留在表里。第二处和第三处是 `setpgid` 与 `tcsetpgrp` 都在父子两边各调一次。第四处最容易漏：`signal(7)` 写明 `execve` 把已经装了处理函数的那些信号重置成默认，但被设成忽略的那些保持不变。shell 为保护自己把 SIGINT 和 SIGTSTP 设成了忽略，孩子继承下来，`execvp` 过去之后还是忽略，这个作业就按不停也按不断了。`s6.c` 的 `-inherit` 选项专门演示：不恢复默认动作时启动一个 `sleep 60`，实测连按 Ctrl-C 和 Ctrl-Z 都没有反应。还原屏蔽字那一行也不能省，屏蔽字会跨 `execve` 保留。

父亲登记完作业，若是前台作业就得等它让出终端，办法正是上一步的结论：

```c
static void wait_fg(const sigset_t *prev) {
  while (fg_pgid) sigsuspend(prev);
  if (tcsetpgrp(shell_tty, shell_pgid) < 0) out("jsh: tcsetpgrp back failed\n");
}
```

SIGCHLD 一直屏蔽着，读 `fg_pgid` 时不会被改到一半；`sigsuspend` 原子地放行并挂起，关上了那个会丢信号的窗口。作业一旦结束或被停住，处理函数就把 `fg_pgid` 清零，shell 立刻把终端收回自己名下。

处理函数要应付四种结局，而且因为信号不排队，一次调用里要把变化的孩子都收干净：

```c
  for (;;) {
    int st;
    pid_t w = waitpid(-1, &st, WNOHANG | WUNTRACED | WCONTINUED);
    if (w <= 0) break;
    int j = find(w);
    if (j < 0) continue;
    if (WIFSTOPPED(st)) {
      jobs[j].state = STOP;
      outj(j, "stopped sig=", WSTOPSIG(st));
```

`WUNTRACED` 和 `WCONTINUED` 让 `waitpid` 不只报告死亡，也报告暂停与继续，作业表因此跟得上全部三种状态。剩下两个内置命令就简单了：`fg` 把作业的进程组设成终端的前台进程组，再给整个组送一个 SIGCONT，然后和启动前台作业一样等下去；`bg` 只送 SIGCONT，终端留在 shell 手里。两者都用 `killpg`，因为一条命令将来可能是一整条管道。

`test.py` 在伪终端里把它驱了一遍，下面是实测的会话：

```
jsh: pid=1881174 pgid=1881174 sid=1881174
jsh$ echo hello
jsh: started 1 pgid=1881175 fg fgpgrp=1881175        前台作业拿到了终端
hello
[1] exited 0
jsh$ sleep 60 &
jsh: started 1 pgid=1881181 bg fgpgrp=1881174        后台作业，终端仍在 shell 手里
jsh$ fg 1
jsh: fg job 1 pgid=1881181 fgpgrp=1881181
^Z[1] stopped sig=20                                 Ctrl-Z 停住的是作业，不是 shell
jsh$ bg 1
[1] continued
jsh$ ^Cfg 1                                          前台没有作业时按 Ctrl-C，shell 无动于衷
jsh: fg job 1 pgid=1881181 fgpgrp=1881181
^C[1] killed sig=2                                   这次 Ctrl-C 打中的是前台作业
jsh$ cat &
jsh$ [1] stopped sig=21                              后台的 cat 去读终端，被 SIGTTIN 停下
```

`fgpgrp` 这一列是 `tcgetpgrp` 当场读出来的，它在前台作业和 shell 之间来回切换，这就是“把作业调到前台”在内核里的全部含义。20 和 2 说明 Ctrl-Z 与 Ctrl-C 送的是 SIGTSTP 和 SIGINT，而且只落在前台进程组。最后那个 21 是 SIGTTIN，后台的 `cat` 刚启动就去读终端于是被停住，这正是平时把一个要读输入的程序放到后台之后它立刻停下的原因。

这一整套机制的形状是被 1980 年前后的硬件决定的：一台机器配一个物理终端，要在一块屏幕上轮流切换几个作业，于是有了会话、进程组和那几个专管暂停继续的信号。今天随手就能开出几十个伪终端，这套编号反而用得少了，但它把“用进程组给一批进程定向发信号”和“用一个号码表示谁有权用这台设备”示范了一遍，容器的进程命名空间用的还是同一套思路。

## 参考来源

- 卡内基梅隆大学 15-213《Introduction to Computer Systems》2026 年秋第 17 讲 "Exceptional Control Flow" 与配套习题课、2015 年秋第 15 讲 "ECF: Signals"、Shell Lab 实验说明，位向量与信号不排队、安全处理函数的准则、`fork` 前屏蔽 SIGCHLD、`sigsuspend` 与 `sigaction` 包装
- 斯坦福大学 CS110《Principles of Computer Systems》2021 年秋第 10、11 讲，2022 年冬第 11、12 讲，2021 年冬 Assignment 4，同步与异步信号之别、不可重入函数的危害、`sigwait` 加屏蔽的同步模型、`setitimer`、`setpgid` 与 `tcsetpgrp` 需父子各调一次
- 加州大学伯克利分校 CS162 2026 年秋第 4 讲与 Homework 2 的 shell 作业说明，进程组、前台终端归属与子进程信号处置的继承
- 南京大学《操作系统：设计与实现》2026 年春第 8 讲，终端的来历、Ctrl-C 怎样由字符变成信号、会话与进程组的 API 及其历史包袱
- 麻省理工学院 6.828 2005 年秋第 10 讲，UNIX V6 由接收方自己投递信号、改写用户栈使处理函数返回后回到原处
- Linux man-pages 6.9.1 的 `signal(7)`、`signal-safety(7)`、`sigaction(2)`、`signalfd(2)`，默认动作表、可异步信号安全函数集合、`sa_flags` 与系统调用重启规则
- IEEE Std 1003.1 基本定义第 11 章“General Terminal Interface”与 `tcsetpgrp` 的说明，以及 ISO/IEC 9899:2011 第 7.14 条与第 7.14.1.1 条

本小节的图均为本书自绘，源文件在 `fig/` 目录；代码在 `code/` 目录。
