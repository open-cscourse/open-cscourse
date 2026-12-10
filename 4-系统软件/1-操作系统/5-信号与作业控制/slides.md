# 信号与作业控制

## 本小节内容

- 信号机制
- 信号的竞争与同步等待
- Shell 与作业控制

## 为什么需要信号

- 进程是封闭的：只会执行自己的指令
- 但外界总有"必须打断它"的事件
  - 用户按了 Ctrl-C
  - 后台子进程退出了，尸体要收
  - 除以零、定时器到点、管道断了
- 硬件层：异常与中断（内核的事）
- 应用层：**信号**

## 信号 = 异常控制流的软件延伸

- 内核在应用的控制流里强行插入一次函数调用
- 执行完回到原处
- 极其有用：没有它就没有作业控制
- 也极其难写对
  - 处理函数与主流程**真并发**
  - 共享同一份全局数据
  - 信号会丢、会合并、会在最糟的时刻到达

# 信号机制（Signals）

## 信号是一条没有内容的消息

- 内核发给进程的极短消息
- 携带的全部信息：
  - 它的类型编号
  - 它到达了
- 没有发送者、没有时间戳、没有参数、没有正文

## 常见信号（x86-64 Linux 编号）

| 编号 | 名称 | 默认动作 | 事件 |
| --- | --- | --- | --- |
| 2 | SIGINT | 终止 | Ctrl-C |
| 8 | SIGFPE | Core | 除零 |
| 9 | SIGKILL | 终止 | 不可改 |
| 11 | SIGSEGV | Core | 段错误 |
| 13 | SIGPIPE | 终止 | 写断管道 |
| 14 | SIGALRM | 终止 | 定时器 |
| 17 | SIGCHLD | 忽略 | 子进程变状态 |
| 19 | SIGSTOP | 停止 | 不可改 |

## 更多作业控制相关信号

| 编号 | 名称 | 默认动作 | 事件 |
| --- | --- | --- | --- |
| 1 | SIGHUP | 终止 | 终端挂断 |
| 3 | SIGQUIT | Core | Ctrl-\\ |
| 15 | SIGTERM | 终止 | `kill` 默认 |
| 18 | SIGCONT | 继续 | 恢复运行 |
| 20 | SIGTSTP | 停止 | Ctrl-Z |
| 21 | SIGTTIN | 停止 | 后台读终端 |
| 22 | SIGTTOU | 停止 | 后台写终端 |

## 编号不要写死

- Linux 有 31 个标准信号（1–31）
- `kill -l` 列出全部
- 具体编号**与体系结构相关**
  - x86-64 / ARM 一套；MIPS / Alpha 另一套
- 代码里永远写 `SIGINT`，不写 `2`

## 两个不可改的例外

- `SIGKILL` 与 `SIGSTOP`
  - 不可捕获、不可屏蔽、不可忽略
- 目的：给超级用户留一个**确定可用**的手段
  - 否则程序装满空处理函数就无人能管
- 另一条忠告
  - 忽略硬件异常类信号（如除零）
  - → 肇事指令反复重执行，状态不可知

## 32 位位图定下了上限

- 内核用一个无符号长整数的比特位表示信号
- 32 位 → 最多 32 种
- Linux 0.11 定义 22 种
  - 20 种来自 POSIX.1
  - `SIGUNUSED`（占位）、`SIGSTKFLT`（堆栈错）
- 今天的 31 个标准信号就是这个布局长出来的

## 动机：Shell 的僵尸

- Shell 长期运行，不能积累资源
- 前台作业：`fork` 后 `waitpid` 顺手回收
- 后台作业（`&`）：Shell 不等它
  - 它退出 → 僵尸
  - Shell 不退出 → 永远不回收
- 后果不是内存耗尽，而是**PID 用完**
- 需要的是"被通知"：`SIGCHLD`

## 发送：内核检测到的事件

- 除零 → `#DE` → `SIGFPE`
- 非法访存 → `#PF` → `SIGSEGV`
- 子进程状态变化 → `SIGCHLD`
- 向读端全关的管道写 → `SIGPIPE`

## 一条完整的因果链

`Segmentation fault (core dumped)` 是怎么来的：

- 硬件异常
- 内核异常处理
- 发信号给进程
- 进程没装处理函数
- 执行默认动作（终止 + 转储核心）
- Shell 发现子进程被信号杀死
- Shell 打印这行提示

## 发送：kill 系统调用

```c
int kill(pid_t pid, int sig);
int raise(int sig);              /* = kill(getpid(), sig) */
int killpg(pid_t pgrp, int sig); /* = kill(-pgrp, sig) */
```

- 名字是历史包袱：早期多数信号默认就是终止
- `kill(pid, SIGCONT)` 一点也不"杀"

## kill 的 pid 参数被重载

| `pid` | 目标 |
| --- | --- |
| `> 0` | 该进程 |
| `== 0` | 调用者所在进程组 |
| `< -1` | 进程组 `abs(pid)` |
| `== -1` | 有权限的所有进程 |

- `/bin/kill -9 24818` → 单个进程
- `/bin/kill -9 -24817` → 整个进程组
- 权限：同 uid，或 root

## 发送：键盘

- Ctrl-C 送出的只是一个字符 ETX（0x03）
- 内核的终端行规程认出它 → `SIGINT`
- 发给**前台进程组的每一个进程**
- Ctrl-Z → `SIGTSTP`，Ctrl-\\ → `SIGQUIT`
- `stty -a` 看绑定，而且可以改
- "发给谁"需要会话与进程组 → 第三个主题

## 投递：两个位向量

- 存在进程上下文里
- **pending**：发出但未接收
  - 发送：置第 $k$ 位；接收：清第 $k$ 位
- **blocked**（信号掩码）：暂时不许投递
  - 可以被"发送"，不会被"接收"
  - 由 `sigprocmask` 读写
- 三个状态：已发送 → 待处理 → 已接收

## 最重要的后果：信号不排队

- 每种类型最多**一个**待处理信号
- 已有待处理的类型 $k$ → 后来的同类**直接丢弃**
- 处理函数被调次数 ≠ 信号被发次数
- 结论：**不能用信号计数**
  - 一个信号只说"至少发生了一次"
  - 像一个没有数字的通知红点

## 反面例子

```c
volatile int counter = 0;
void handler(int sig) { counter++; }
...
for (int i = 0; i < 10; i++)
    if (fork() == 0) exit(0);
while (counter < 10) { }   /* 大概率挂死 */
```

- 三个子进程几乎同时退出 → 只置一次位
- 父进程醒来只执行一次处理函数

## 投递发生在什么时刻

内核即将从内核态返回进程 $p$ 的用户态时：

1. 算 `pnb = pending & ~blocked`
2. `pnb == 0` → 直接回到下一条指令
3. 否则取 `pnb` 中编号最小的 $k$，强迫接收
4. 对所有置位的 $k$ 重复，最后回到下一条指令

## 这个流程解释了什么

- 一个待处理信号最多被接收一次（接收时清位）
- 不在 CPU 上的进程不会"立刻"响应
  - 投递点在返回用户态那一刻
- 编号小的信号先被处理（按位序扫）

## 同步信号（trap）

- `SIGSEGV` `SIGFPE` `SIGILL` `SIGBUS`
- 进程自己的某条指令造成的
- **同一个时间片内**、肇事指令紧后方执行
- 难以恢复
  - 返回 → 回到肇事指令 → 再次出错 → 死循环
  - 要么改掉原因（如 `mmap` 补上映射）
  - 要么 `_exit` / `siglongjmp` 不回去

## 异步信号（interrupt）

- `SIGINT` `SIGCHLD` `SIGALRM` `SIGTERM`
- 外部事件引起，产生时进程常不在 CPU 上
- 处理函数通常在**下一个时间片开始**时执行
- 打断的是一条无辜指令 → 处理完回去很合理
- 这就是为什么 trap 的默认动作是死、interrupt 不是

## 默认动作：POSIX 的五种

- Term：终止进程
- Core：终止并转储核心
- Ign：忽略
- Stop：停止直到收到 `SIGCONT`
- Cont：让停止的进程继续

教科书常简化成三类（终止 / 停止 / 忽略）

## 三种处理方式

- `SIG_IGN`：忽略
- `SIG_DFL`：执行默认动作
- 处理函数地址：**捕获**

## 注册：signal

```c
typedef void (*sighandler_t)(int);
sighandler_t signal(int signum, sighandler_t handler);
```

- 返回之前的处置方式，出错 `SIG_ERR`
- 处理函数只有一个参数：信号编号
- 没有任何办法通过参数传状态
  - 只能用全局变量
  - 这是后面所有并发麻烦的源头

## 典型写法

```c
static volatile sig_atomic_t interrupted = 0;

static void handle_sigint(int sig) {
    interrupted = 1;          /* 只置标志 */
}

int main(void) {
    signal(SIGINT, handle_sigint);
    while (!interrupted) pause();
}
```

- 装上之后 Ctrl-C 不再能终止它
- 但 `kill -9` 照样有效

## signal 的三个不可靠之处

- 捕获后自动恢复 `SIG_DFL`（System V 语义）
  - 必须在处理函数里重新武装
  - 重新武装之前到来的同类信号会杀掉进程
- 处理期间不屏蔽同类信号 → 可被自己递归打断
- 被打断的慢速系统调用返回 `EINTR`
  - 是否自动重启因系统而异

## 解决：sigaction

```c
struct sigaction {
    void     (*sa_handler)(int);
    sigset_t   sa_mask;    /* 处理期间额外屏蔽 */
    int        sa_flags;   /* SA_RESTART、SA_NODEFER */
};
int sigaction(int signum, const struct sigaction *act,
              struct sigaction *oldact);
```

- CSAPP 的 `Signal()` 包装：清空 `sa_mask` + `SA_RESTART`

## 隐式屏蔽与嵌套

- 隐式屏蔽：处理期间自动屏蔽**同类型**信号
  - `SIGINT` 处理函数不会被另一个 `SIGINT` 打断
  - 除非置了 `SA_NODEFER`
- 但**不同类型**可以嵌套
  - 主程序 → S → T → S → 主程序
- 想知道谁能打断谁？
  - 在处理函数里逐个 `raise`，看哪些导致重入

## Linux 0.11 的两套方法

- `sys_signal()`：传统的那套
- `sys_sigaction()`：可靠的那套
- `sys_sgetmask()` / `sys_ssetmask()`：读写屏蔽码
- `task_struct` 里：
  - `sigaction[32]`：每信号的动作与属性
  - `signal`、`blocked`：两个 32 位位图
- 注释书直言：`signal()` 在某些时刻**可能丢信号**

## 0.11 的 signal 就是不可靠语义

```c
void handler(int sig) {
    printf("The signal is %d\n", sig);
    signal(SIGINT, SIG_DFL);   /* 内核其实已自动恢复 */
}
```

- 第一次 Ctrl-C 打印一行
- 第二次 Ctrl-C 直接把程序打死
- "必须重新武装" + "各系统不一致"的活标本

## 处理函数是怎么被插进控制流的

- 返回用户态时，不直接跳回被打断的指令
- 在用户栈上构造一个帧
  - 保存被打断处的 PC 与处理器状态
- 把返回地址改成处理函数入口
- 处理函数结束 → 蹦床代码 → 内核（`sigreturn`）
- 内核恢复上下文，程序像什么也没发生过

## UNIX V6：发送方只置一个标志

- `kill`/`psignal` 在目标 `proc` 结构里置位，提高优先级
- **真正的投递由接收方自己完成**
  - 因为接收方的栈可能已被换出
  - 必须先给调度器机会把它装回内存
- 标志放 `proc` 不放 `u` 结构：`u` 也可能被换出
- `issig()` 的调用点：`sleep`、`trap`、时钟中断

## UNIX V6：psig 的手脚

- 修改陷入帧和用户栈
- 把保存的 PC **和 PSW** 都压到用户栈
  - 处理函数很可能改条件码，PSW 也要恢复
- 所以返回用 `rtt`（恢复 PC + PSW）
  - 而不是 `rts`（只恢复 PC）

## UNIX V6 的两个缺陷

- `kill` 发现已有待处理信号就**覆盖** → 信号会丢
- `psig` 清零 `u_signal[0]` 防重入
  - 处理函数必须自己再 `ssig` 重新武装
  - 武装之前来的第二个信号直接终止进程
- `sigaction` 的 `sa_mask` 就是来替掉这套做法的

## Linux 0.11 的 do_signal()

`int 0x80` 中断处理程序里的**信号预处理程序**：

1. 先处理 `SIG_IGN` / `SIG_DFL`
2. 把内核栈上的 `eip` 存为 `old_eip`
   - 再把 `eip` 替换成 `sa_handler`
3. 把"原 `esp`"向下扩展 7–8 个长字，放进若干值

→ `iret` 回用户态时就从处理函数开始执行

## 0.11 往用户栈上放了什么

- `old_eip`：原返回地址
- `eflags`、`edx`、`ecx`：原用户程序寄存器
- `eax`：系统调用的返回值
- `blocked`（可选）：允许重入时才需保存屏蔽码
- `signr`：信号值
- `sa_restorer`：信号活动恢复函数指针

## sa_restorer：谁来收尾

- 不是用户设定的（用户只给了信号值和句柄）
- 由 C 函数库提供的一小段汇编
  - Libc 2.2.2 里叫 `__sig_restore` / `__masksig_restore`
- 处理函数 `return` 时就返回到它
  - 丢掉信号值，弹回 `eax`/`ecx`/`edx`/`eflags`
  - 必要时恢复屏蔽码，最后跳回 `old_eip`
- 现代 Linux 换成了 `sigreturn` 系统调用

## 0.11 的两个工程取舍

- 信号识别只在**即将返回用户态**时进行
  - 还要检查代码段选择符确认目标是用户任务
  - 因为任务在内核态执行时不可抢占
- 初始任务 `task[0]` 被显式排除
  - 注释原话：`task[0] cannot have signals`
- 这把"投递发生在内核/用户边界"坐实了

## “存疑”：现代 UNIX 把信号排队了吗

- 有讲义说"现代 UNIX 用队列避免丢信号"
- 标准信号（1–31）**至今仍然不排队**
  - 同类合并的行为没有变
- 真正排队的是 POSIX 实时信号
  - `SIGRTMIN` 到 `SIGRTMAX`，用 `sigqueue` 发送
  - 可以携带一个整数或指针负载
- 写代码按"标准信号不排队"做最坏假设

## 处理函数安全性的根本原因

- 处理函数是一条与主程序**并发**的逻辑流
- 共享同一个地址空间里的全部数据
- 不是新进程，也不是新线程
  - 在同一个线程的栈上被硬塞进去执行
- 主流程改到一半的数据结构，它都可能看到

## 为什么 printf 是雷

- `printf` → `vfprintf` → `_IO_flockfile` 锁住流
- 主流程持锁时被打断
  - 处理函数去抢同一把锁
  - 持锁者要等处理函数返回 → **死锁**
- 即使没锁：stdio 缓冲区指针可能不一致 → 内存破坏
- `malloc` 同理：空闲链表在分配中途不一致

## 异步信号安全

- 定义：可重入，或本身不会被信号打断
- POSIX 保证 117 个函数安全
  - `man 7 signal-safety`
- 列表里几乎全是系统调用
  - libc 很少，C++ 标准库一个也没有

## 安全 vs 不安全

| 安全 | 不安全 |
| --- | --- |
| `_exit`、`write`、`read` | `exit`、`printf`、`sprintf` |
| `wait`、`waitpid`、`kill` | `malloc`、`free`、`new` |
| `sleep`、`alarm`、`sigprocmask` | 所有 stdio、所有 STL |

- `write` 是**唯一**异步信号安全的输出函数

## 自己写安全输出：SIO

- `ssize_t sio_puts(char s[])`
- `ssize_t sio_putl(long v)`
- `void sio_error(char s[])`
- `sio_printf`：只支持 `%c %s %d %u %x %%` 和 `l`/`z`
- 还要注意 `exit` vs `_exit`
  - `exit` 跑 `atexit` + 刷 stdio → 不安全

## 安全处理函数六条准则

| | 内容 |
| --- | --- |
| G0 | 尽可能简单：置个标志就返回 |
| G1 | 只调异步信号安全的函数 |
| G2 | 进入存 `errno`，返回前恢复 |
| G3 | 访问共享数据时屏蔽所有信号 |
| G4 | 全局变量声明 `volatile` |
| G5 | 全局标志声明 `volatile sig_atomic_t` |

## G2：为什么必须存 errno

```c
void handler(int sig) {
    int olderrno = errno;
    /* ... */
    errno = olderrno;
}
```

- 主流程刚从失败的 `read` 返回，还没看 `errno`
- 处理函数里的 `waitpid` 把它改成了 `ECHILD`
- 主流程得出完全错误的结论

## G5：为什么限定"标志"

- `volatile sig_atomic_t` 只保证**单次**读或写原子
- `flag++` 不原子：读、加、写三步，会丢更新
- 只做整体赋值（`flag = 1`）才算"标志"
- 要计数就加临界区，或改用 `sigwait`

## 一个重要的转向

- 即使遵守全部准则，异步处理函数仍然难写
- 常见评价：信号是 UNIX 设计里最糟的部分之一
  - 核心抱怨：它会在非常糟糕的时刻被调用
- 近年教学路线：**干脆不用处理函数**
  - 先把感兴趣的信号全部屏蔽
  - 在主流程里同步取出来处理
- → 下一个主题

# 信号的竞争与同步等待（Signal Races and Synchronous Waiting）

## 把它当成并发问题

- **竞争条件**：事件顺序不可预测，某些顺序会出错
- **临界区**：不能被从中间打断的一段代码
- 信号语境下的关键性质：
  - 在某信号被屏蔽时执行的代码，相对它的处理函数是**原子**的
  - 处理函数只会在这段代码之前或之后执行

## 屏蔽信号的接口

```c
int sigprocmask(int how, const sigset_t *set, sigset_t *oldset);
int sigemptyset(sigset_t *set);
int sigfillset(sigset_t *set);
int sigaddset(sigset_t *set, int signum);
int sigdelset(sigset_t *set, int signum);
```

- `sigset_t` 就是一个位向量（概念上 32 个布尔值）
- **必须**先 `sigemptyset`/`sigfillset`
  - 否则继承一组随机信号

## how 的三个取值与推荐用法

```c
sigset_t mask, prev;
sigemptyset(&mask);
sigaddset(&mask, SIGINT);
sigprocmask(SIG_BLOCK, &mask, &prev);
/* 临界区 */
sigprocmask(SIG_SETMASK, &prev, NULL);
```

- `SIG_BLOCK` 进、`SIG_SETMASK` 配旧值出
- 别用 `SIG_UNBLOCK` 收尾
  - 本来就被外层屏蔽的会被错误解除
  - 保存/恢复可以安全嵌套任意层

## 纠正一个常见误解

- 被屏蔽的信号**不会排队**
- 屏蔽只是推迟投递
- 屏蔽期间到达的同类信号照样合并成一个位
- 解除屏蔽时只会收到一次
  - 不管这期间"发"了多少次

## 竞态一：作业表先删后加

```c
void handler(int sig) {                 /* SIGCHLD */
    pid_t pid;
    while ((pid = waitpid(-1, NULL, WNOHANG)) > 0)
        deletejob(pid);
}
...
pid_t pid = fork();
if (pid == 0) { execve(...); }
addjob(pid);
```

- 隐含假设：父进程先执行到 `addjob`
- 调度器从未做这样的承诺

## 竞态一：症状

```
Sun Jan 27 03:57:30 PDT 2019
Job 27981 removed from job list.
Job 27981 added to job list.
```

- 子进程跑得快（比如就是个 `date`）
- `SIGCHLD` 先到 → 删一个还没添加的作业
- 父进程才慢慢 `addjob`
- 结果：死作业永远留在表里

## 竞态一：修法

```c
sigprocmask(SIG_BLOCK, &mask_chld, &prev);  /* fork 之前 */
pid_t pid = fork();
if (pid == 0) {
    sigprocmask(SIG_SETMASK, &prev, NULL);  /* 子进程必须解除 */
    execve(...);
}
sigprocmask(SIG_BLOCK, &mask_all, NULL);    /* 保护作业表 */
addjob(pid);
sigprocmask(SIG_SETMASK, &prev, NULL);
```

## 竞态一：三个易漏的细节

- 必须在 `fork` **之前**屏蔽
  - `pid` 这个值要到 `fork` 返回才存在
  - 子进程在那之前已经可以运行、可以退出
- 屏蔽集会被子进程继承，且跨 `execve` 保留
  - 不恢复 → 被 exec 的程序带着屏蔽的 `SIGCHLD` 跑
  - bug 出在一个你根本没写的程序里
- 处理函数内访问作业表也要 `sigfillset` 屏蔽

## 继承规则表

| 项目 | 跨 `fork` | 跨 `execve` |
| --- | --- | --- |
| 屏蔽集 | 继承 | 保留 |
| 待处理信号 | **清空** | 保留 |
| `SIG_IGN` 处置 | 继承 | **保留忽略** |
| 自定义句柄 | 继承 | **重置为默认** |
| 定时器 | **清零** | 保留 |
| pgid / sid | 继承 | 保留 |
| 会话首领标志 | **不继承** | 保留 |

## 这张表的内核证据

Linux 0.11 的 `copy_process()`：

```c
p->signal = 0;   /* 待处理信号位图清零 */
p->alarm  = 0;   /* 报警定时值清零 */
p->leader = 0;   /* 进程的领导权是不能继承的 */
```

- 自定义句柄跨 `exec` 必然重置
  - 新地址空间里根本没有旧处理函数的代码

## 竞态二：等前台作业

```c
static volatile pid_t fgpid = 0;

static void waitForForeground(pid_t pid) {
    fgpid = pid;
    while (fgpid == pid) { }
}
static void reapProcesses(int sig) {
    while ((pid = waitpid(-1, NULL, WNOHANG)) > 0)
        if (pid == fgpid) fgpid = 0;
}
```

## 竞态二：死锁的顺序

1. `fork`，子进程立刻跑完
2. `SIGCHLD` 到，处理函数执行
3. 此刻 `fgpid` 还是 0 → 处理函数什么也不做
4. 主流程才把 `fgpid` 设成 `pid`
5. 进入循环，而那个子进程已被回收过
6. 永远不会有第二个 `SIGCHLD` 来清零

→ **死锁**：在等一件永远不会发生的事

## 查竞态的三步套路

1. 找出可能被并发修改的共享数据
   - 哪些全局变量既被主流程、又被处理函数读写
2. 构造并确认一个会出错的事件顺序
   - 代码隐含了什么顺序假设？什么调度能打破它
3. 用并发手段强制正确的顺序
   - 哪里需要屏蔽？哪些操作必须原子

## 临界区的两个实践难点

- 放在哪里
  - 全局链表：处理函数遍历打印，主流程增删
  - 每一次指针更新都必须原子
  - 否则处理函数会看到半截链表
- 不能太大
  - 大部分时间在临界区里 → 信号被长时间推迟
  - 程序变得不响应

## SIGCHLD 的语义

- 子进程**状态变化**时发给父进程
  - 终止、崩溃、被停止、从停止中继续
- 默认动作：忽略
  - 所以前面所有 `fork` 例子不装处理函数也没事
- 但**回收不是可选的**
- 装处理函数 → 不阻塞地完成回收

## SIGCHLD 处理函数必须循环

```c
static void sigchld_handler(int sig) {
    int olderrno = errno;
    pid_t pid;
    while ((pid = waitpid(-1, NULL, WNOHANG)) > 0) {
        /* 用安全方式更新状态 */
    }
    if (pid < 0 && errno != ECHILD) sio_error("waitpid");
    errno = olderrno;
}
```

- 不循环：信号合并 → 漏收
- 不加 `WNOHANG`：第二次调用会阻塞 → 卡住主流程

## waitpid 的三种返回值

| 返回 | 含义 |
| --- | --- |
| `> 0` | 观察到这个 pid 的状态变化 |
| `0` | 有子进程但无状态变化（因 `WNOHANG` 不阻塞） |
| `-1` | 出错；`errno == ECHILD` 表示没子进程了 |

- 循环条件写 `<= 0`，不是 `< 0`

## waitpid 的三个标志

| 标志 | 作用 |
| --- | --- |
| `WNOHANG` | 无状态变化就返回 0 |
| `WUNTRACED` | 子进程**停止**也算状态变化 |
| `WCONTINUED` | 子进程**继续**也算（Linux 扩展） |

- 三个按位或 = "报告任何变化，但不阻塞"
- 正是 Shell 的 `SIGCHLD` 处理函数需要的

## 解读状态字

- `WIFEXITED` / `WEXITSTATUS`：正常退出及退出码
- `WIFSIGNALED` / `WTERMSIG`：被信号杀死及哪个信号
- `WIFSTOPPED` / `WSTOPSIG`：被停止
- `WIFCONTINUED`：已继续

## 一个微妙的安全点

- `SIGCHLD` 处理函数的 `waitpid` 循环里写 `counter++`
- `++` 不是原子的，但这里安全
  - 内核在处理某信号期间隐式屏蔽该类型
  - 这个处理函数不会被另一个 `SIGCHLD` 重入
- 但如果主流程也写 `counter`，安全性就没了

## 用作业控制信号做同步

- `SIGSTOP` / `SIGCONT` 也能在程序里用
  - A 停住自己等 B，B 准备好了给 A 发 `SIGCONT`
- 配合 `WUNTRACED` 就是一个**屏障**原语
  - 工作进程每轮结束 `raise(SIGSTOP)`
  - 协调者 `waitpid(pid, NULL, WUNTRACED)` 收齐全体
  - 再给下一轮要工作的发 `SIGCONT`
- 用途：并行归并排序、工作进程池（farm）

## 等待信号：写法一（忙等）

```c
while (!pid)
    ;
```

- 正确，但极其浪费
- 进程在 CPU 上空转
- Shell Lab 之类的作业通常直接禁止

## 等待信号：写法二（睡一秒）

```c
while (!pid)
    sleep(1);
```

- 安全，但太慢
- 响应延迟最高一秒
- 交互式 Shell：命令结束要等一秒才回提示符

## 等待信号：写法三（pause，有竞态）

```c
while (!pid)
    pause();        /* Race! */
```

- 致命窗口：在"检查 `pid`"与"进入 `pause`"之间
- 信号恰好到达 → 处理函数执行完 → `pause` 才开始睡
- 要等的那个信号已经过去了 → **永不返回**
- "先 `SIG_UNBLOCK` 再 `pause`"也有同样的缝

## 等待信号：写法四（sigsuspend）

```c
int sigsuspend(const sigset_t *mask);
```

等价于不可被打断地执行：

```c
sigprocmask(SIG_SETMASK, &mask, &prev);
pause();
sigprocmask(SIG_SETMASK, &prev, NULL);
```

- 睡到一个**不在** `mask` 里的信号到来且其处理函数结束
- 返回 `-1`，`errno == EINTR`（唯一的返回方式）

## sigsuspend 标准用法

```c
sigemptyset(&mask); sigaddset(&mask, SIGCHLD);
sigprocmask(SIG_BLOCK, &mask, &prev);

pid = 0;
if (fork() == 0) { /* 恢复屏蔽集再 exec */ }

while (!pid)
    sigsuspend(&prev);      /* prev 里没有 SIGCHLD */

sigprocmask(SIG_SETMASK, &prev, NULL);
```

## sigsuspend 的两个死锁陷阱

- **传错掩码**
  - 把仍含 `SIGCHLD` 的当前屏蔽集传进去
  - 睡眠期间照样屏蔽 → 永远醒不过来
  - 要传"去掉目标信号"的那个集合
- **忘了先屏蔽**
  - 写法三的竞争窗口又回来了
  - `sigsuspend` 的原子性以"事先屏蔽"为前提

## 为什么 `--` 比赋值更敏感

- 出临界区时把 `counter--` 放在解除屏蔽之后：危险
- 把 `flag = false` 放在解除屏蔽之后：没事
- `--` 是读-改-写，被插在中间会丢更新
- 整体赋值是幂等的、不依赖旧值
- 这就是 G5 里"标志"那个限定的实际意义

## sigwait：把异步变同步

```c
sigset_t monitored;
sigemptyset(&monitored);
sigaddset(&monitored, SIGCHLD);
sigaddset(&monitored, SIGALRM);
sigprocmask(SIG_BLOCK, &monitored, NULL);   /* 尽早屏蔽 */

while (...) {
    int delivered;
    sigwait(&monitored, &delivered);
    switch (delivered) { ... }
}
```

## sigwait 的关键性质

- 阻塞直到 `set` 里某个信号到来
- 把编号写进 `*sig`，并从待处理集合里**取走**
- **它不在乎这些信号是不是被屏蔽的**
  - 恰恰相反，屏蔽是前提
  - 屏蔽让默认动作与异步处理函数都不执行
- 若调用时已有待处理信号，立刻返回

## sigwait 模型的好处

- 没有处理函数 → 没有重入问题
  - 主流程里可以放心 `printf`、`malloc`、用 STL
- 没有并发的两条流 → 没有共享全局变量的竞态
  - 所有状态都可以是局部变量
- Ctrl-C / Ctrl-Z 的默认行为被自然覆盖
  - 想退出还有 Ctrl-\\（`SIGQUIT` 不在监视集里）

## sigwait 模型的代价

- 响应不够及时
  - 只在走到 `sigwait` 时才处理
- 等待时进程是阻塞的
  - 想边干活边等，得把活切小或放到别的线程
- 不能等所有信号
  - `SIGKILL`/`SIGSTOP` 不可屏蔽
  - trap 类（`SIGSEGV`…）写了也没意义
- 屏蔽集被子进程继承 → `fork` 后必须解除

## 一个新冒出来的问题

- 以前用 `sleep(5)` 歇一会儿，现在不行
  - 睡在 `sleep` 里时不在 `sigwait` 上
  - 信号得不到及时处理，`sleep` 本身也会被打断
- 办法：把"歇一会儿"也变成一个信号
  - 让内核 5 秒后给自己发 `SIGALRM`
  - 照常在 `sigwait` 里等

## alarm

```c
unsigned int alarm(unsigned int seconds);
```

- `seconds` 秒后给自己发一个 `SIGALRM`
- 返回上一个定时器的剩余秒数（没有则 0）
- `alarm(0)` 取消
- 周期触发：在处理函数里重新 `alarm`
  - 装个处理函数打印一行 + `alarm(1)` → 每秒响一次

## setitimer

```c
struct itimerval {
    struct timeval it_interval;  /* 后续周期；{0,0} 只响一次 */
    struct timeval it_value;     /* 首次到期；{0,0} 停掉 */
};
int setitimer(int which, const struct itimerval *new,
              struct itimerval *old);
```

- 分辨率到微秒

## setitimer 的三类计时

| `which` | 计什么 | 信号 |
| --- | --- | --- |
| `ITIMER_REAL` | 真实（墙上）时间 | `SIGALRM` |
| `ITIMER_VIRTUAL` | 用户态 CPU 时间 | `SIGVTALRM` |
| `ITIMER_PROF` | 用户态 + 内核态 | `SIGPROF` |

- 每类只有**一个**定时器
- `alarm` 和 `setitimer(ITIMER_REAL,...)` 共用一个

## 常用小封装

```c
static void setAlarm(double duration) {
    int sec  = (int)duration;
    int usec = (int)(1000000 * (duration - sec));
    struct itimerval next = {{0, 0}, {sec, usec}};
    setitimer(ITIMER_REAL, &next, NULL);
}
```

- `it_interval = {0,0}` → 一次性

## 模式一：带超时的命令（timeout）

- `fork` 子进程跑目标命令
- 紧接着 `alarm(duration)`
- 同时等两件事：`SIGCHLD` 和 `SIGALRM`
  - `SIGCHLD` 先到 → 回收，用子进程退出码
  - `SIGALRM` 先到 → `kill(child, SIGKILL)`
  - 退出码约定 $128 + \text{signo}$（`SIGKILL` → 137）
- Linux 自带 `timeout`：默认 `SIGTERM`，超时码 124

## 模式二：带超时的读取

- 目标：`tgets(buf, size, timeout_secs)`
- 装 `SIGALRM` 处理函数 + `alarm(n)` + 阻塞读
- 关键：处理函数**不能带** `SA_RESTART`
  - 否则被打断的读会自动重启 → 超时失效
  - 要让它返回 `-1` 且 `errno == EINTR`
- 还要判断唤醒自己的是不是 `SIGALRM`
  - 处理函数里置一个 `volatile sig_atomic_t` 标志
- 返回前取消定时器、恢复原处理函数

## 模式三：按时间表调度

- 把要做的事按时间排序，维护一个游标
- 启动时 `raise(SIGALRM)` 踢一下节拍器
- `sigwait` 循环里：
  - `SIGALRM` → 做掉当前时刻该做的事，`setAlarm(间隔)`
  - `SIGCHLD` → 回收已完成的子进程
  - `SIGINT` → 杀掉在跑的子进程、停掉定时器
- 把"定时 + 子进程生命期 + 用户中断"统一成单线程事件循环

## 内核一侧：xv6 的 alarm 实验

```c
int sigalarm(int ticks, void (*handler)());
int sigreturn(void);
```

- 每消耗 $n$ 个滴答的 CPU 时间，调一次用户函数
- 返回时程序从被打断处原样继续
- `sigalarm(0, ...)` 取消

## xv6 alarm：实现要点

- `struct proc` 加字段：间隔、句柄地址、剩余滴答
- 在 `usertrap()` 里处理，只在 `which_dev == 2` 时递减
- 到点了：把陷入帧里的 PC 改成句柄地址
  - 这就是 V6 `psig` 手法的现代版本
- 保存**全部**寄存器（整个陷入帧），由 `sigreturn` 恢复
  - 特别注意 `a0`：`sigreturn` 的返回值也写 `a0`
- 触发后要**重新武装**
- 必须**防重入**：句柄未返回不得再次触发

## 这个实验把抽象落到地上

- 为什么信号必须由接收方在返回用户态时投递
- 为什么要保存和恢复完整上下文
- 为什么要防重入
- `sigreturn` 到底在干什么
- 本质：在用户态实现了一个原始的中断/缺页框架
  - 同样的技术可以用来在应用层处理缺页

# Shell与作业控制（Shells and Job Control）

## Shell 就是一个普通用户程序

```c
while (1) {
    printf("> ");
    if (fgets(cmdline, MAXLINE, stdin) == NULL) break;
    if (feof(stdin)) exit(0);          /* Ctrl-D */
    eval(cmdline);
}
```

- 读一行、求值、再读一行
- 这就是**读取—求值循环**（read-eval loop）

## eval 的骨架

```c
int bg = parseline(cmdline, argv);
if (argv[0] == NULL) return;              /* 空行 */
if (builtin_command(argv)) return;        /* 内建命令 */

pid_t pid = fork();
if (pid == 0) {
    if (execve(argv[0], argv, environ) < 0) {
        printf("%s: Command not found.\n", argv[0]);
        exit(1);
    }
}
if (!bg) waitpid(pid, NULL, 0);
else     printf("%d %s", pid, cmdline);
```

## 内建命令与外部程序的分界

- 必须内建的：
  - `cd`：`chdir` 改的是**当前进程**的工作目录
  - `exit`/`quit`：要结束的是 Shell 自己
  - `jobs`/`fg`/`bg`/`kill`：操作 Shell 的作业表
- 其余一律 `fork` + `exec`

## exec 失败后子进程必须退出

- `execve` 返回了 = 它失败了（成功永不返回）
- 此时子进程还在执行 Shell 的代码
- 若让它 `return` → 回到 `main` 的循环
- 于是两个 Shell 抢同一个终端的输入
- 必须 `exit`

## 为什么 fork/exec 要分开

- 看起来浪费：复制地址空间，立刻丢掉
- 但那个窗口是唯一能让子进程**替自己**布置环境的地方
  - 重定向文件描述符
  - `setpgid` 换进程组
  - 恢复信号屏蔽集与处置方式
- 固定签名的 `forkexec` 表达不了 `( c1 ; c2 ) | c3`
- 两个调用也各有独立用途
  - 只 `fork`：并行处理
  - 只 `exec`：`/bin/login` → `/bin/sh`

## 路径查找

- `execve` 要求完整路径
- 支持直接敲 `wc`：把 `PATH` 按 `:` 切开依次试
- `execvp` 干的就是这件事（`p` = path）
  - 内部对每个候选调一次 `execve`，`ENOENT` 就试下一个
- Berkeley 的作业特意禁用 `execvp`，要求自己写一遍

## 从内核一侧验证同一件事

南大 ICS PA：

- 实现 `SYS_execve`
- 内建 Shell 用 `setenv("PATH", "/bin", 0)` 配路径
- 再调 `execvp`
- 内核必须在文件不存在时正确返回 `ENOENT`（2）
  - 否则 `execvp` 的遍历逻辑就断了
- 库里还要把负返回值取负存进 `errno` 并返回 `-1`

## Shell 是一门编程语言

- **基于文本替换的极简语言**，只有字符串一种类型
  - 算术要靠 `expr`
- 语义 = 把命令翻译成系统调用
  - `open`、`dup2`、`pipe`、`fork`、`execve`、`waitpid`
- 语法成分
  - 预处理 `$(...)`、`<(...)`
  - 重定向 `> < 2>`；顺序 `;` `&&` `||`
  - 管道 `|`；后台 `&`；分组 `( ... )`

## 这门语言的三个坑

- 优先级不明确
  - `ls > a.txt | cat` 在 bash 和 zsh 行为不同
  - 所以脚本靠 shebang 固定解释器
- 文本数据责任自负
  - 文件名里有空格就是灾难
- 重定向是 Shell 做的，不是命令做的

## 经典困惑：sudo 三明治

```sh
$ echo hello > /etc/a.txt
bash: /etc/a.txt: Permission denied

$ sudo echo hello > /etc/a.txt
bash: /etc/a.txt: Permission denied
```

- `>` 由**当前这个没有特权的 Shell** 在 `fork` 之前执行
- `sudo` 根本没参与
- 要特权写：`sudo sh -c 'echo hello > /etc/a.txt'`

## Shebang

- 文件头两字节是 `#!`
- 内核的 `execve` 把这一行当作解释器和参数
- 并把脚本文件本身作为参数追加进去
- 这是**内核**特性，不是 Shell 的功能

## 零依赖的 Shell

- 来自 xv6 的 `sh.c`
- 完全建立在系统调用之上，零库函数依赖
  - 可用 `-ffreestanding` 编译、直接 `ld` 链接
- 支持重定向、管道、后台执行、`( ... )` 组合
- 结论：OS 的 API 与应用程序互相成就
  - `fork`/`execve`/`exit`/`pipe`/`dup` 这组极简接口
  - 整个应用世界能在上面长出来

## 更好的 Shell 语言：rc

- Plan 9 的 `rc`
- 核心改动：**不再对输入做二次解析**（除显式 `eval`）
  - 变量是显式的列表，不是待分词的字符串
  - 拼接也是显式的 → 空格灾难消失
- 语法更像 C，不像 Algol
- `<{cmd}` 多重输入管道（传 `/dev/fd/4` 之类的名字）
  - `diff <{echo hi} <{echo bye}`

## 更好的 Shell 语言：es

- `rc++`，目标是让功能可以干净地被覆写
- 把 `cmd1 | cmd2` 重写成 `%pipe {cmd1} {cmd2}`
- 而 `%pipe` 是用户可以重新定义的
  - 管道、重定向都变成可覆写的默认实现
- 代价：需要词法作用域 + 垃圾回收
- 设计原则：最小功能 + 好的默认值 + 允许用户替换
  - 同 Emacs、exokernel
- 公平地说，它们没流行起来（PowerShell 同病相怜）

## 重定向：一句话实现

在 `fork` 之后、`exec` 之前，让子进程把自己的 0/1/2 指到别处。

```c
int fd_in  = open(infile,  O_RDONLY | O_CLOEXEC);
int fd_out = open(outfile, O_WRONLY|O_CREAT|O_TRUNC|O_CLOEXEC, 0644);
if (fork() == 0) {
    dup2(fd_in,  STDIN_FILENO);
    dup2(fd_out, STDOUT_FILENO);
    execve(...);
} else { close(fd_in); close(fd_out); waitpid(...); }
```

## dup2 的语义

- `dup2(oldfd, newfd)`
  - 先关掉 `newfd`（如果开着）
  - 再让 `newfd` 指向 `oldfd` 的**同一个打开文件描述**
- 程序照常往 1 号写，字节就流进文件

## 重定向的四个要点

- 依赖：描述符表跨 `fork` 复制、跨 `execve` 保留
  - 被 exec 的程序对此一无所知
  - 这正是"文件描述符是一层间接"的价值
- 多余的描述符要关；`O_CLOEXEC` 可自动关
- 必须做在子进程里
  - 否则 Shell 自己的标准输出被永久改掉
- `>` = `O_WRONLY|O_CREAT|O_TRUNC`；`>>` = `O_APPEND`

## 一道检验题

```sh
echo a > x ; echo b > x          # x 里只有 b
( echo a ; echo b ) > x          # x 里有 a 和 b
```

- 第一行：两次 `open`、两次 `O_TRUNC`，后者冲掉前者
- 第二行：只 `open` 一次
  - 两个子进程**共享同一个打开文件描述**
  - 也就共享同一个文件偏移量

## 管道

```c
int pipe(int fds[2]);   /* fds[0] 读端，fds[1] 写端 */
```

- 写进 `fds[1]` 的字节可从 `fds[0]` 读出
- 中间数据暂存在内核的有限容量缓冲区
- **`pipe` 必须在 `fork` 之前调用**
  - 端点要在子进程诞生时就存在
  - 否则兄弟进程之间没法建通道

## 二元管道的完整实现

```c
int fds[2]; pipe(fds);
pids[0] = fork();
if (pids[0] == 0) {
    close(fds[0]); dup2(fds[1], STDOUT_FILENO); close(fds[1]);
    execvp(argv1[0], argv1);
}
close(fds[1]);
pids[1] = fork();
if (pids[1] == 0) {
    dup2(fds[0], STDIN_FILENO); close(fds[0]);
    execvp(argv2[0], argv2);
}
close(fds[0]);
```

## 关端点是管道编程的全部难点

三个进程、五次 `close`，一个都不能少。

- 读端读到 EOF，当且仅当**所有**写端描述符都被关闭
  - 读者没关继承来的写端 → 永远等自己
- 所有读端关闭后再写 → `SIGPIPE`，`write` 返回 `EPIPE`
  - 写者没关继承来的读端 → 管道填满 → 永久阻塞
- "程序莫名挂住"几乎总是漏关了某个管道 fd

## 容量有限是一个特性

- 写满 → 写者阻塞；读空 → 读者阻塞
- **流控是自动的**，上层什么都不用做
- 各段并发运行
  - `time sleep 5 | sleep 10` ≈ 10 秒，不是 15 秒
- `pipe2(fds, O_CLOEXEC)` 省掉子进程里的 `close`

## 任意长度的管道

- $n$ 个命令需要 $n-1$ 个管道
- Shell 先把全部管道建好，再循环 `fork` 出 $n$ 个子进程
- 第 $i$ 个：
  - `dup2` 第 $i-1$ 个管道读端 → stdin
  - `dup2` 第 $i$ 个管道写端 → stdout
  - 然后**关掉继承到的所有管道 fd**
- Shell 自己也把所有管道 fd 关掉

## 两条顺序纪律

- 必须先把整条流水线全部启动，再去等任何一个
  - 否则 `cat big | wc -l` 死锁
  - `cat` 写满管道阻塞，而读者还没创建
- Shell 要等流水线的**所有**进程
  - 否则其余变成僵尸

## 进程树的形状

- xv6 的 `sh` 把 `ls | sort | tail -1` 解析成 `ls | (sort | tail -1)`
- 为管道的每一侧都 `fork` 一次
- 真正的进程树里会出现嵌套的 Shell 进程
- 不是必须的，但会改变可观察行为
  - 比如 `sleep 10 | echo hi` 什么时候返回

## 后台作业

- `&` 只影响一件事：Shell 等不等它
- 进程本身完全不知道自己是"前台"还是"后台"
- 后台：打印 `[jid] (pid) cmdline`，立刻回提示符

## 作业的定义

- **作业**（job）= 由**一条命令行**创建的全部子进程
- `cat w.txt | sort | uniq | wc -l`
  - 一条命令行、一个作业、四个进程
- 任何时刻最多一个前台作业
- 后台作业可以有任意多个

## 作业表里记什么

- 作业号（JID）：Shell 自己分配，命令行上写 `%5`
- 进程组号
- 状态：Running / Stopped / Done
- 组成它的进程及各自 pid
- 原始命令行文本（`jobs` 要打印）

## 作业表是共享数据

- 主流程 `fork` 后往里加
- `SIGCHLD` 处理函数改状态或删除
- → 每一次修改都必须是临界区
- → `fork` 前要先屏蔽 `SIGCHLD`
- 这就是第二个主题的两个经典竞态

## 一条有用的纪律

- 让整个 Shell 里**只有一处** `waitpid`
  - 放在 `SIGCHLD` 处理函数里
- 前台等待不用 `waitpid`
  - 用 `sigsuspend` 睡着
  - 直到检查作业表发现前台作业已不在前台
- 回收逻辑集中一处，状态机容易推理

## 核心问题：Ctrl-C 发给谁

- 终端不管这事，它只送出一个字符
- 内核收到 ETX 后要找一个"当前的进程"
- 可是"当前"很麻烦
  - 整棵进程树，有的前台有的后台
  - 一个进程还可能打开多个终端
- 要求：终止**所有**前台进程，不误伤后台

## UNIX 的答案：三级结构

| 层级 | 编号 | 创建 | 继承 |
| --- | --- | --- | --- |
| 会话 session | SID | `setsid()` | `fork` 继承 |
| 进程组 pgroup | PGID | `setpgid()` | `fork` 继承，`exec` 保留 |
| 进程 | PID | `fork()` | — |

- 一个会话最多关联一个控制终端

## 会话

- 一次登录的范围；登录 Shell 就是会话首进程
- `init` → `getty`，或 `sshd` → `fork` → `openpty`
  - 创建会话，把终端作为**控制终端**
  - 新 Shell 的 stdin/stdout/stderr 都指向它
- 首进程也被称为**控制进程**
- 小陷阱：会话不是 `login` 创建的，`login` 只是继承
  - 0.11 的 `init()`：关句柄 → `setsid()` → exec `/bin/sh`

## setsid 与 SIGHUP

- 调 `setsid()` 的进程
  - 成为新会话首领
  - 同时成为新进程组组长
  - **脱离原控制终端** → 守护进程就这么做
- 退出登录 → 会话里所有进程被终止
  - 机制：首领退出时向全体发 `SIGHUP`
- `nohup` = 让程序忽略这个信号活下来

## 进程组：信号投递的单位

- 最常见的用途：Ctrl-C 终止**整组**
- `cat x | grep foo | more`
  - 三个命令同一个进程组
  - 一次 Ctrl-C 全部结束
- 组长 = 进程号等于进程组号的那个进程

## 相关接口

```c
pid_t getpgrp(void);
pid_t getpgid(pid_t pid);
int   setpgid(pid_t pid, pid_t pgid);  /* (0,0)：自己当组长 */
pid_t tcgetpgrp(int fd);
int   tcsetpgrp(int fd, pid_t pgrp);
```

- NJU 的评价：太不优雅了
  - `tcsetpgrp` 尤其是个"迷惑 API"

## 前台与后台进程组

- 每个控制终端**恰好一个**前台进程组
- 其他组都是后台组；控制终端对应 `/dev/tty`
- 前台组收：Ctrl-C → `SIGINT`、Ctrl-Z → `SIGTSTP`
- 后台组对控制终端读写
  - `SIGTTIN`（读）/ `SIGTTOU`（写、改设置）
  - **整组**进入停止状态，不只是动手的那个
  - 目的：防止多个作业抢同一个键盘

## Shell 第一步：每个作业自己一组

- Shell 从标准 Shell 启动时处于前台进程组
- 它 `fork` 的子进程默认也在这个组
  - → Ctrl-C 会把 Shell 自己打死
- 办法：子进程 `exec` 前调 `setpgid(0, 0)`
  - PGID = 自己的 PID
- 一条流水线：全部设成**领头进程的 PID**

## setpgid 必须父子双方都调

- 父进程 `setpgid(pid, pid)`，子进程 `setpgid(0, 0)`
- 看着多余，但谁先跑不确定
- 只靠父进程不行
  - 第一个进程可能先跑完退出
  - 那个 pid 不再是有效 PGID，`setpgid` 失败
- 只靠子进程也不行
  - 子进程可能还没被调度，父进程已经要用这个 PGID

## Shell 第二步：把终端交出去

- `tcsetpgrp(STDIN_FILENO, pgid)`
- 对需要精细控制终端的程序是必需的
  - `cat`、`more`、`vi`、`emacs`
  - 简化版 Shell Lab 明确说"别在你的 Shell 里跑 `vi`"
- 同样要**父子双方都调**，即使失败也要调
- 后台进程调它会招来 `SIGTTOU`
  - 子进程必须先屏蔽或忽略 `SIGTTOU`
- 作业离开前台后，Shell 必须把终端**收回来**

## Shell 第三步：两种设计

- **转发式**
  - Shell 不调 `tcsetpgrp`，始终是前台组
  - 装 `SIGINT`/`SIGTSTP` 处理函数
  - 用 `killpg(pgid, sig)` 转发给前台作业
  - CMU 的 tsh 走这条路
- **转移式**
  - `tcsetpgrp` 把终端真正交给作业的进程组
  - 终端驱动直接投递，Shell 不插手
  - Shell 必须忽略 `SIGINT`/`SIGTSTP`/`SIGTTOU`
  - 真实 Shell 走这条路
- 共同要求：**Shell 不能被 Ctrl-C 打死**

## fg 与 bg

- `fg %n`
  - 作业号 → PGID
  - `killpg(pgid, SIGCONT)`
  - 标记前台运行，`tcsetpgrp` 交出终端
  - 等它离开前台
- `bg %n`
  - `killpg(pgid, SIGCONT)`
  - 标记后台运行，立刻回提示符，不转移终端

## Ctrl-Z 与停止状态

- 前台组收到 `SIGTSTP`，默认停止（`ps` 里是 `T`）
- Shell 通过 `waitpid(..., WUNTRACED)` 得知
  - `WIFSTOPPED` 为真
- 标记作业 Stopped，收回终端，打印提示符
- `SIGSTOP` vs `SIGTSTP`
  - `SIGSTOP` 不可捕获不可屏蔽
  - `SIGTSTP` 可以 → 编辑器能先恢复屏幕和终端设置

## 别忘了继承规则

- Shell 把 `SIGINT` 设成 `SIG_IGN`
- 被它 `exec` 出来的子程序也会继续忽略 `SIGINT`
  - 几乎肯定不是你想要的
- 稳妥做法：子进程 `exec` 前显式恢复 `SIG_DFL`
  - 并恢复屏蔽集
- 分界线就在 `fork` 与 `exec` 之间那几行

## 内核一侧：0.11 的 do_exit()

- 若是会话首领且有控制终端 → **释放终端**
  - `tty_table[tty].pgrp = 0`
- 若是首领 → `kill_session()`
  - 扫任务数组，向同会话号的进程发 `SIGHUP`
- 自己置 `TASK_ZOMBIE`，保存退出码
- `tell_father()` 给父进程发 `SIGCHLD`

## 用 ps 把机制看出来

- 状态字段第一个字母
  - `S` 睡眠、`T` 停止、`R` 运行
- 第二个字母
  - `s` 会话首领、`+` 属于前台进程组
- 按一下 Ctrl-Z 再 `ps w`
  - 整个前台作业的所有进程都变成 `T`

## 历史包袱

- 会话和进程组是在**伪终端还不存在**的年代发明的
- 它把"进程"硬绑到了"设备"上
  - 才需要 `setsid`/`setpgid`/`tcsetpgrp` 这一堆
- 今天我们并不需要这个机制
  - `tmux`/Sway/GNOME 各自管理多个 pty
  - 需要的语义其实只是"进程组"
  - Android：每个 app 不同用户 → 杀光该用户的进程
  - Snap：AppArmor + seccomp + namespaces 沙箱
- 但它是 POSIX 的一部分，于是留到今天

## 终端的血统比计算机长

- 键盘形式最早追溯到公元前的水力管风琴
- 1500 年代：击奏弦鸣乐器的前身
- 打字机：擒纵机构（按键储能，松手走一个字符）
  - QWERTY（1860s）据说是为**降低**速度减少卡键
- 电传打字机：为电报设计，"这头打字那头打印"
  - 1920s 的 Telex 用 5 位 Baudot 码，比计算机还早

## 里程碑：VT100

- DEC，1978 年
- 首个完整实现 ANSI 转义序列的终端
- 80 × 24 字符显示成为事实标准
- 从打字机继承来的核心能力只有一个：`putchar`

## 今天的字符集里全是打字机的遗迹

- Shift / Caps Lock：让字锤或字模上移，切换字符集
- CR（`\r`, 0x0D）：打印头回行首
- LF（`\n`, 0x0A）：纸向上送一行
  - 机械上分开 → Windows 用 `\r\n`，UNIX 用一个 `\n`
  - 试试 `print('Hel\rlo')`
- Space / Backspace：移动 ±1 个位置
- Tab：跳到下一个 tabstop → 所以叫"制表符"

## 终端只是一个字节流设备

- 输入侧：按键编码成 ASCII 送进 OS
  - 按 Shift 本身不产生数据
- 控制字符也在 ASCII 表里
  - Ctrl-C = ETX（0x03）
  - Ctrl-D = EOT（0x04）
- ASCII 表里没有的 → 转义序列
  - 颜色、光标移动、Sixel 图形

## 行编辑和回显是操作系统干的

- `read(STDIN_FILENO, buf, size)` 并不立刻返回按键码
- 你甚至可以左右移动光标、退格修改
- 这些都是内核的终端行规程在**规范模式**下做的
  - 缓冲整行，处理退格与删除，负责回显
  - 把配置的控制字符翻译成信号
  - 直到按回车才把整行交给 `read`
- `stty -a` 看全部配置
- 关回显 / 切 raw 模式 = 编辑器和 TUI 的第一件事

## Ctrl-C 的完整故事

1. 按下组合键
2. 终端编码成一个字节 0x03 送给内核
3. 行规程发现这个字节绑定了 `SIGINT`
4. 查出这个终端的前台进程组
5. 给那个组里每一个进程发 `SIGINT`
6. 没装处理函数的进程执行默认动作终止

前面讲的所有机制在这条链上各占一环。

## 伪终端：想要多少就有多少

- 硬件终端早就没了，但"终端"这个抽象还需要
- 一对设备提供双向通道
  - **主设备**（PTY master）→ 终端模拟器
  - **从设备**（PTY slave）→ Shell，作为其控制终端
- 打开 `/dev/ptmx` → 主设备 fd + 从设备编号
  - 你看到的 `/dev/pts/0` 就是这么来的

## 伪终端为什么能骗过 Shell

- 从设备上挂着完整的行规程
- 跑在里面的 Shell 以为面对的是真终端
- 会话、进程组、前台切换全都照常工作
- 用户：`xterm`、`tmux`、VS Code 终端、`ttyd`、`sshd`
  - `sshd` 接受连接后 `fork`，调 `openpty`

## 伪终端的有趣应用

- **录屏器**
  - 所有流出主设备的字符都经你的手
  - 连同时间戳记录下来就能回放
  - `ttyrec` / `ttyplay`，数据量比视频小几个数量级
- **超越字符**
  - Sixel（DEC VT200 就想到了）
  - 一个字符编码一个 6×1 像素开关列，颜色靠调色板
  - Kitty、Windows Terminal 等都支持 → 终端里显示图片

## 本小节回顾

- 信号 = 没有内容的消息；不排队；投递在返回用户态时
- 处理函数是并发流 → 六条安全准则
- 屏蔽造原子性；`sigsuspend` 原子等待；`sigwait` 变同步
- 定时信号 + 事件循环 = 可控的异步
- Shell = 读取—求值循环 + `fork`/`exec`/`dup2`/`pipe`
- 作业控制 = 会话 + 进程组 + 终端前台组
- Ctrl-C 是一个字符，不是一个信号
