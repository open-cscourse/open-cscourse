# C 语义、标准库与运行时环境

## 本小节要回答的问题

- 学 C 时默认的三件事，都不是语言本身给的
    - 语句按顺序执行：只对**抽象机**成立
    - `printf`、`malloc` 本来就有：来自**标准库**
    - 从 `main` 开始、到 `main` 结束：靠**运行时环境**
- 重点：没有操作系统时，怎样自己把这三层搭起来

## 本小节的范围

- C 语法、指针、结构体：见“C 语言基础”
- `malloc`/`free` 的实现：见“内存管理与堆分配器”
- ELF、链接脚本、加载器、`ld.so`：见“汇编、目标文件、链接与装载”
- 系统调用与内核侧 errno：见“陷入与系统调用”
- `execve` 初始栈、`environ`、`exit`：见“进程”
- 固件引导、AM 各扩展概览：见“启动与裸机编程”

## C 抽象机与未定义行为

## 抽象机与可观测行为

- C 程序 = 状态机：栈帧列表 + 全局变量（见“操作系统概论”）
- 标准的语义只针对**抽象机**，与优化无关
- 实现 = 编译器 + 运行时环境，只需保证**可观测行为**一致
    - `volatile` 访问；结束时文件内容；交互设备 I/O 的次序
    - C11 5.1.2.3 第 6 段（C99 为第 5 段）
- 先后关系：副作用 + **序列点**（C11 改称 sequenced-before）
    - `f() + g()` 的调用次序没有规定
    - 两个序列点之间改同一对象两次（`i = i++`）是 UB

## 四类“标准不管”的行为

| 类别 | 含义 | 例子 |
|---|---|---|
| 未指定 | 几种可能任选其一 | 实参求值顺序 |
| 实现定义 | 选定一种并写进文档 | `int` 位宽、`char` 有无符号 |
| 区域特定 | 依国家与语言而定 | 扩展字符集、小数点 |
| 未定义 | 不施加任何要求 | 越界、空指针、有符号溢出 |

- 实现定义的选择多半写在 ABI 手册里
- UB 的两个理由：零开销；兼容各家硬件

## 整数运算里的 UB

| 表达式（32 位补码 `int`） | 结果 |
|---|---|
| `UINT_MAX + 1` | 0（无符号按模回绕） |
| `INT_MAX + 1`、`-INT_MIN` | UB |
| `1 << 31`、`1 << 32`、`1 << -1` | UB |
| `1 / 0`、`INT_MIN / -1`、`INT_MIN % -1` | UB |

- 硬件各不相同：除零时 x86 异常，RISC-V 得全 1，MIPS 不可预测
- 编译器假设没有 UB：整段删除、溢出检查被折叠
- 应对：`-fsanitize=undefined`、`-fwrapv`、`-ftrapv`

## C 标准库：输入输出、错误处理与长跳转

## libc 是什么

- ISO C 规定接口与行为，不规定实现
- POSIX 另加一层：`unistd.h`、`fcntl.h`、`pthread.h`
    - `fopen`/`printf` 是 ISO C；`open`/`fork` 是 POSIX
- 常见实现
    - glibc：最全，包袱最重
    - musl：短小，适合单步调试
    - newlib：嵌入式，对下层要求极低
    - klib：南大实验里自己补全的裸机库

## libc 的三类函数

| 类别 | 例子 | 裸机上 |
|---|---|---|
| 纯计算 | `memcpy`、`qsort`、`atoi` | 自己写一份 |
| 依赖 ISA/ABI | `va_arg`、`setjmp`、`<stdint.h>` | 编译器提供或用汇编写 |
| 封装 OS | `printf`、`malloc`、`exit`、`getenv` | 由运行时环境替代 |

- libc **不只是**系统调用的薄封装
- libc 之上几乎不再需要机器相关代码

## klib：自己写库函数

- PA 把运行时环境拆成两半
    - 架构相关：AM（`halt`、`putch`、`heap`）
    - 架构无关：klib（`memcpy`、`printf`、`malloc`）
- `memcpy` 在任何 ISA 上都是同一份 C 代码
    - 放进 AM 只会每个 ISA 重复一遍
- 方法：逐个读 `man 3`，写出行为一致的实现

## 易错的库函数

- `strcpy` 必须复制末尾 `'\0'`
    - 漏了可能“碰巧正确”：附近恰好全是 0
- `memcpy` 区间重叠是 UB，要用 `memmove`
- `strncpy` 不保证 `'\0'` 结尾，还会把剩余部分填 0
- `malloc` 返回地址要满足最严格对齐（常为 16）
- 起步版 `malloc`：从 `heap.start` 往前推指针，`free` 什么也不做

## memmove：看复制方向

```c
void *memmove(void *dst, const void *src, size_t n) {
    unsigned char *d = dst;
    const unsigned char *s = src;
    if (d < s) {
        for (size_t i = 0; i < n; i++) d[i] = s[i];
    } else if (d > s) {
        for (size_t i = n; i > 0; i--) d[i - 1] = s[i - 1];
    }
    return dst;
}
```

- 目的在前：从前往后；目的在后：从后往前

## 编译器会自己调用库函数

- 结构体赋值、大数组初始化 → `memcpy`/`memset`
- 识别出的清零或复制循环 → `memset`/`memcpy`
- `printf("hi\n")` → `puts("hi")`
- GCC 要求独立环境也必须提供
    - `memcpy`、`memmove`、`memset`、`memcmp`
- `-fno-builtin`：禁止这类识别和替换

## printf 家族：一份核心，多个外壳

| 函数 | 输出去向 |
|---|---|
| `printf` | `stdout` |
| `fprintf` | 任意流 |
| `sprintf` | 内存 |
| `snprintf` | 内存，最多 n 字节，返回应写长度 |

- 不要复制粘贴：只写一份格式化核心
- glibc/musl 以 `vfprintf` 为核心
- klib：`vsnprintf` 核心 + `putch` 逐字符输出

## 用 stdarg 传递剩余参数

```c
int printf(const char *fmt, ...) {
    char buf[256];
    va_list ap;
    va_start(ap, fmt);
    int n = vsnprintf(buf, sizeof(buf), fmt, ap);
    va_end(ap);
    for (char *p = buf; *p; p++) putch(*p);
    return n;
}
```

## 可变参数的规则

- **默认实参提升**：`char`/`short` → `int`，`float` → `double`
    - `va_arg(ap, char)`、`va_arg(ap, float)` 都是错的
- **格式串与实参类型必须一致**，否则是 UB
    - `__attribute__((format(printf, 1, 2)))` 让编译器核对
- `%d` 输出 `INT_MIN`：先取负再转换会溢出

```c
unsigned long u = x < 0 ? -(unsigned long)x : (unsigned long)x;
```

## va_list 依赖 ABI

- i386 的老技巧：`int *args = (int *)&fmt + 1;`
    - 假设参数在栈上连续、`int` 与指针一样长
    - x86-64、RISC-V、AArch64 上都不成立
- x86-64 System V：`va_list` 是结构体
    - `gp_offset`、`fp_offset`、`overflow_arg_area`、`reg_save_area`
    - 序言把 6 个整数寄存器 + 8 个向量寄存器存进 176 字节保存区
    - `%al` 告诉被调用者用了几个向量寄存器
- RISC-V：`va_list` 就是指针
    - 序言把 `a*` 存到栈参数正下方，重新连成数组

## 流 = 描述符 + 缓冲区

- `FILE *`：一个 fd + 一块用户态缓冲区 + 状态位
- gdb 里 `p *stdout`（glibc）
    - `_fileno`：描述符
    - `_IO_buf_base` / `_IO_buf_end`：缓冲区边界
    - `_IO_write_base` / `_IO_write_ptr`：未交给内核的部分
- 目的：**批处理**
    - 一次系统调用上万周期；1024 次 `write` 合成 1 次

## 一个极简的 FILE

```c
typedef struct { int fd, mode; char *buf;
                 size_t cap, len; int err, eof; } MyFILE;

int my_putc(int c, MyFILE *f) {
    if (f->mode == _IONBF) {
        char ch = c;
        return write(f->fd, &ch, 1) == 1 ? c : EOF;
    }
    f->buf[f->len++] = c;
    if (f->len == f->cap || (f->mode == _IOLBF && c == '\n'))
        if (my_fflush(f) == EOF) return EOF;
    return (unsigned char)c;
}
```

- `my_fflush` 循环调用 `write`，直到写完（处理短计数）

## 三种缓冲模式

| 模式 | 何时写出 | 默认用于 |
|---|---|---|
| 全缓冲 `_IOFBF` | 满、`fflush`、`fclose`、`exit` | 文件；重定向后的 `stdout` |
| 行缓冲 `_IOLBF` | 以上，再加 `'\n'` | 连终端的 `stdout` |
| 无缓冲 `_IONBF` | 每次调用 | `stderr` |

- `setvbuf` 在第一次读写前改模式
- 读行缓冲的 `stdin` 前，glibc 会先冲刷 `stdout`
    - 呼应“可观测行为”：提示语先于等待输入

## 缓冲解释的现象

- `printf` 调试要加 `\n`：否则崩溃时输出还在缓冲区
- `./a.out` 与 `./a.out | cat` 输出时机不同
- `fork` 前有残留 → 父子各打印一遍（见“进程”）
- 向管道持续输出要主动 `fflush`
- CS162 的对比
    - `printf` + `sleep(10)` + `printf`：10 秒后整行出现
    - 两次 `write`：前半句立刻出现

## 缓冲区也要内存

- newlib：第一次 `printf` 时 `malloc` 一块缓冲区
    - `malloc` → `sbrk` → 运行时环境的 `_sbrk`
- `_sbrk` 总是失败 → 退化为逐字符 `write`
- 在 `_sbrk` 里用 `printf` 调试 → 无限递归
    - 正确做法：`sprintf` 到局部数组，再直接 `_write`
- stdio 并不独立：它依赖下层运行时提供堆

## 读写接口的坑

- `getc` 返回 `int`
    - 0–255 是数据，`EOF`（通常 −1）是结束或出错
    - 存进 `char` 会让 `0xFF` 与 `EOF` 混淆
- `while (!feof(f))` 会多处理一次
    - `feof` 只在读**已经**失败后才为真
    - 应检查读函数返回值，再用 `feof`/`ferror` 区分
- `gets` 已从 C11 删除，用 `fgets`

## stdio、原始 I/O 与 RIO

| 场景 | 用什么 |
|---|---|
| 普通文件 | stdio |
| 信号处理函数里 | `write` 等原始系统调用（异步信号安全） |
| 网络套接字 | RIO、libevent、libuv |
| 需要元数据或极致性能 | 原始系统调用 |

- stdio 的好处：省系统调用、自动处理短计数
- RIO：`rio_readn`/`rio_writen` 重试到完成，`rio_readlineb` 按行读

## errno 的语义

- ISO C 只定义 `EDOM`、`ERANGE`、`EILSEQ`；其余来自 POSIX
- 每线程一份：glibc 中是 `(*__errno_location())`
- **只在失败后才有意义**
    - 成功的调用也可能改它；库函数从不把它清零
    - 先查返回值，确认失败后立刻读
- `strtol` 这类：调用前 `errno = 0`，调用后看是否 `ERANGE`
- 内核负错误码 → `errno`：见“陷入与系统调用”

## 把错误码翻译成文字

- `strerror(e)`：返回描述字符串
- `perror(s)`：向 `stderr` 打印 `s: 描述`
- `err(1, "open %s", path)`：带程序名打印并退出
    - `warn` 不退出；`errx`/`warnx` 不附加 errno 描述
- 到处都是 "No such file or directory"：都是 `ENOENT`
- `LANGUAGE=zh_CN` 后变成中文：区域特定行为
- 后来的接口：pthread 直接返回错误码，不用 errno

## setjmp 与 longjmp

```c
int  setjmp(jmp_buf env);
void longjmp(jmp_buf env, int val);
```

- `setjmp`：调用一次，返回多次
    - 第一次返回 0
    - 每次 `longjmp` 后再“返回”一次 `val`（0 变成 1）
- `longjmp`：永不返回
- 跨越多层调用的 `goto`

## 例子：从深层调用中报错

```c
static jmp_buf on_error;

static void parse_number(const char *s) {
    if (!isdigit((unsigned char)*s)) longjmp(on_error, 2);
}

int main(void) {
    switch (setjmp(on_error)) {
    case 0: parse_file("input.txt"); puts("ok"); break;
    case 1: puts("I/O error");                    break;
    case 2: puts("syntax error");                 break;
    }
}
```

- PA 2016：`raise_intr` 直接 `longjmp` 回 `cpu_exec` 主循环

## 语义：在栈帧列表上做标记

- `setjmp(buf)`
    - 记下栈帧列表的深度、栈顶帧的 PC；返回 0
- `longjmp(buf, x)`
    - 截回到记下的深度，恢复 PC
    - 让那次 `setjmp` 返回 `x`（`x` 为 0 时用 1）
- 推论：**只能跳回尚未返回的函数**
    - 否则记下的位置已被别的栈帧占用，是 UB

## 实现：保存被调用者保存寄存器

```asm
setjmp:                 # a0 = jmp_buf
    sd   ra,  0(a0)
    sd   sp,  8(a0)
    sd   s0, 16(a0)     # ... 直到 s11 存到 104(a0)
    li   a0, 0
    ret
longjmp:                # a0 = jmp_buf, a1 = val
    ld   ra,  0(a0)
    ld   sp,  8(a0)
    ld   s0, 16(a0)     # ... 直到 s11
    seqz a0, a1
    add  a0, a0, a1     # val 为 0 时返回 1
    ret
```

## 为什么只存这些

- `setjmp` 是一次普通函数调用
    - 调用者保存寄存器本来就不保证保留
- 需要保存的只有：`ra`、`sp`、`s0`–`s11`（RV64 共 14 个）
    - x86-64：`rbx`、`rbp`、`r12`–`r15`、`rsp`、返回地址
- 调试技巧：两次给所有寄存器写特征值
    - 被恢复的 = 被调用者保存
    - 可以据此反推陌生平台的调用约定

## 使用规则

- 只恢复寄存器，不恢复内存
    - `setjmp` 后修改过的非 `volatile` 局部变量：值不确定
- 只能出现在简单上下文：`if`/`switch` 的控制表达式等
    - `x = setjmp(b);` 严格说不合法
- 跳过的栈帧不做清理：内存、文件、锁都不释放
    - C++ 用异常，不用 `longjmp`
- 信号屏蔽字：用 `sigsetjmp(env, 1)`/`siglongjmp`
    - CS:APP：Ctrl-C 后跳回主循环开头

## 为什么要 volatile

```c
jmp_buf b;
int main(void) {
    int n = 0;                /* 应为 volatile int */
    if (setjmp(b) < 3) {
        printf("%d\n", n);
        n++;
        longjmp(b, n);
    }
}
```

- `-O0`：`n` 在栈上，打印 0、1、2 后结束
- `-O2`：`n` 可能在被调用者保存寄存器里
    - 每次被恢复成 0，无休止地打印 0

## setjmp 与协程

- `jmp_buf` = 轻量级寄存器快照
- 协程的 `yield`：`setjmp` 保存自己，`longjmp` 到别人
    - `yield` 本身是函数调用，编译器已处理调用者保存寄存器
- 新协程要切到新栈：只能用几行内联汇编
- glibc 的 `_FORTIFY_SOURCE` 会把跨栈 `longjmp` 误报为攻击
    - 实验框架里用 `-U_FORTIFY_SOURCE`
- 详见“协程与 Go 并发模式”“线程与上下文切换”

## 运行时环境与程序启动

## 运行时环境是什么

- 程序编译成指令后，还不能自己跑起来
    - 谁放进内存？谁准备栈和参数？
    - `printf` 谁实现？结束后去哪里？
- **运行时环境**：一切支撑程序运行、又不在程序自身代码里的东西
    - 加载器、crt0、标准库、动态链接器、内核

## 最简单的运行时环境

- 只需要三样
    1. 一块内存，PC 指向第一条指令
    2. 一种结束的方式（处理器自己不会停）
    3. 正确实现的指令
- “结束”的约定因平台而异
    - NEMU：`nemu_trap` 指令
    - QEMU `virt`：往特殊地址写暗号
    - Linux：`exit` 系统调用
- 足以运行任何纯计算程序 → TRM（图灵机）

## 从需求一路对应到硬件

| 需求 | 运行库 | 抽象机器 API | ISA | 硬件 |
|---|---|---|---|---|
| 计算 | 无 | 无 | 指令 | 处理器 |
| 动态内存 | `malloc` | `heap` | 物理地址空间 | 内存 |
| 结束 | `exit` | `halt` | 约定的特殊指令 | 监控程序 |
| 打印 | `printf` | `putch` | I/O 指令或 MMIO | 串口 |

## 把运行时环境做成库

- 平台相关：NEMU、自制 CPU、QEMU 各不相同
- 直接写：$n$ 个程序 × $m$ 个平台 = $n \times m$ 份代码
- 抽象成 API（如 `halt`），每个平台实现一次
    - 只需 $n + m$ 份，程序与平台解耦
- AM：按历史顺序分五组
    - TRM、IOE、CTE、VME、MPE（详见“启动与裸机编程”）
- PA 主线：模拟器实现硬件 → AM 包装 → 运行更复杂的程序

## TRM：四样东西

```c
extern Area heap;      /* 堆区 [start, end)，main 前确定 */
void putch(char ch);   /* 输出一个字符 */
void halt(int code) __attribute__((noreturn));
void _trm_init(void);  /* 初始化，然后调用 main */
```

- `putch` 放在 TRM：连一个字符都打不出的机器无法调试
- `halt` 在 NEMU/RISC-V 上：`mv a0, %0; ebreak`
- 初始状态：静态数据与镜像一致、堆可用、栈有若干 KiB
- klib 在其上实现 `printf`（用 `putch`）、`malloc`（用 `heap`）

## 宿主环境与独立环境

| | 宿主（hosted） | 独立（freestanding） |
|---|---|---|
| 是否有 OS | 有 | 无 |
| 入口 | `main`，形式由标准规定 | 由实现定义 |
| 结束 | `exit`，返回 `main` 等价 | 效果由实现定义 |
| 标准库 | 全部 | 只保证少数头文件 |
| 例子 | Linux 程序 | 内核、固件、自制 CPU 上的程序 |

- `__STDC_HOSTED__`：宿主为 1，独立为 0

## 独立环境能用什么

- C11 保证的头文件
    - `float.h`、`iso646.h`、`limits.h`、`stdalign.h`
    - `stdarg.h`、`stdbool.h`、`stddef.h`、`stdint.h`、`stdnoreturn.h`
- 只有类型、宏、常量，由编译器随附，不需要库代码
- 所以裸机上
    - `#include <stdio.h>` 能编译，链接时找不到 `printf`
    - `#include <stdint.h>`、`<stdarg.h>` 正常工作

## GCC 的相关选项

| 选项 | 作用 |
|---|---|
| `-ffreestanding` | 目标是独立环境，隐含 `-fno-builtin` |
| `-fno-builtin` | 不把库函数当内建函数 |
| `-nostartfiles` | 不链接 `crt1.o` 等启动文件 |
| `-nodefaultlibs` | 不链接默认库（libc、libgcc） |
| `-nostdlib` | 两者都不要；需要时手动加 `-lgcc` |
| `-static` | 静态链接 |

## 最小程序：Linux 上

```c
/* gcc -static -nostdlib -ffreestanding -O2 min.c */
void _start(void) {
    asm volatile("mov $60, %eax\n"    /* SYS_exit */
                 "xor %edi, %edi\n"
                 "syscall");
}
```

- 没有 `main`，没有 libc；入口是 `_start`
- 程序自己停不下来，必须调用 `exit`
- gdb `starti` 停在第一条指令：普通程序到 `main` 前已执行很多代码

## \_start 为什么用汇编写

- 进程入口：`%rsp` 指向 `argc`，16 字节对齐
- 普通函数被 `call` 进入：多了 8 字节返回地址
    - 编译器按 `%rsp + 8` 是 16 的倍数生成代码
- 用 C 写的 `_start` 被直接跳入：对齐差 8 字节
    - 再调用用 SSE 对齐访存的函数（如 `printf`）→ 崩溃
- 真正的 `_start` 第一件事：对齐栈

## 最小程序：QEMU 裸机

```c
/* riscv64-linux-gnu-gcc -ffreestanding -nostdlib
     -Wl,-Ttext=0x80000000 -O2 a.c
   qemu-system-riscv64 -nographic -M virt -bios none -kernel a.out */
#include <stdint.h>
void _start(void) {
    volatile uint8_t *uart = (uint8_t *)0x10000000;
    *uart = 'A';
    volatile uint32_t *finisher = (uint32_t *)0x100000;
    *finisher = 0x5555;          /* 约定的“通过”暗号 */
}
```

- 入口、输出、结束方式：全都“由实现定义”
- 能用 C 写只因 `-O2` 下没用到栈；`sp` 从未设置

## crt0 的六件事

1. 建栈，并对齐
2. RISC-V：设 `gp`（用 `.option norelax` 包住）
3. 清零 `.bss`；必要时把 `.data` 从加载地址搬到运行地址
4. 取出 `argc`/`argv`/`envp`，设置 `environ`
5. 运行初始化函数（全局构造）
6. 调用 `main`，返回值交给 `exit` 或 `halt`

- 有 OS 时 3 由加载器做；裸机上只能自己做

## 裸机 RISC-V 的 crt0

```asm
    .section .text.entry
    .globl _start
_start:
    .option push
    .option norelax
    la    gp, __global_pointer$
    .option pop
    la    sp, _stack_top
    la    t0, _bss_start
    la    t1, _bss_end
1:  bgeu  t0, t1, 2f
    sd    zero, 0(t0)
    addi  t0, t0, 8
    j     1b
2:  call  _trm_init        # main 返回后 halt
```

## 真实的裸机入口

- AM 在 NEMU 上：`start.S` 只设栈，然后跳 `_trm_init`

```c
void _trm_init(void) {
    int ret = main(mainargs);
    halt(ret);
}
```

- 链接脚本保证入口节在 `.text` 最前面
- PULP
    - PULP-SDK：驱动齐全，构建复杂
    - pulp-runtime：crt0 到 `main` 的最少初始化，只有串口驱动

## Linux 上的 crt

- `gcc -v`：链接了 `crt1.o`、`crti.o`、`crtbegin.o`、`crtend.o`、`crtn.o`
- glibc `_start`（`crt1.o`）：清 `%rbp`、取 `argc`/`argv`、对齐栈
    - → `__libc_start_main(main, argc, argv, ...)`
- `__libc_start_main` 才是真正的初始化
    - `environ`、辅助向量、TLS、栈金丝雀
    - 注册清理函数、运行构造函数 → `main` → `exit`
- Navy 的 crt0：`_start` → `call_main` → `main` → `exit`

## musl 的 \_start\_c

- 汇编只把初始栈指针交给 C 函数

```c
void _start_c(long *p) {
    int argc = p[0];
    char **argv = (void *)(p + 1);
    __libc_start_main(main, argc, argv, _init, _fini, 0);
}
```

## 程序如何结束

- `main` 返回 → 回到 `__libc_start_main` → `exit(ret)`
- `exit` 的顺序（C 标准）
    1. 逆序调用 `atexit` 注册的函数（含析构）
    2. 冲刷并关闭所有流
    3. 交还宿主环境：Linux 上是 `exit_group`
- `_exit`/`_Exit`：跳过 1、2
    - `fork` 的子进程出错时用它，避免重复冲刷
- `abort`：给自己发 `SIGABRT`

## 全局构造：谁在 main 之前调用

```cpp
struct Logger {
    Logger()  { puts("ctor"); }
    ~Logger() { puts("dtor"); }
} g_logger;

int main() { puts("main"); }
```

- Linux 上输出：ctor、main、dtor
- C 中用 `__attribute__((constructor))` 达到同样效果

## 三方协作：.init_array

- 编译器：每个编译单元生成辅助函数，地址写进 `.init_array`
- 链接器：拼接成函数指针数组，标出首尾
- 运行时环境：`main` 之前逐个调用

```c
extern void (*__init_array_start[])(void);
extern void (*__init_array_end[])(void);
for (void (**f)(void) = __init_array_start;
     f < __init_array_end; f++)
    (*f)();
```

- 析构：`.fini_array`，在 `exit` 中逆序执行

## 两个后果

- 自制运行时环境必须**主动**调用
    - PA：Nanos-lite 上 C++ 全局对象没被构造
    - 补一句 `__libc_init_array()`（newlib 提供）即可
    - 链接脚本要 `KEEP(*(.init_array*))`，防止被 `--gc-sections` 丢掉
- 跨编译单元的构造顺序没有保证
    - 静态初始化顺序问题；改用函数内局部静态变量
- 反过来用：AM native 靠全局构造在 `main` 前 `mmap` 出“物理内存”

## libgcc：软件乘除法

- RV32I/RV32E 没有乘除，乘除在 M 扩展里
- 没有 M 时，GCC 把 `a * b`、`a / b` 编译成函数调用

```c
int f(int a, int b) { return a * b + a / b; }
/* -march=rv32e -mabi=ilp32e → call __mulsi3; call __divsi3 */
```

- 这些函数在 **libgcc**：移位、加减、比较实现乘除
- `si` = 32 位整数，`di` = 64 位整数

## libgcc 中的常见成员

| 函数 | 何时出现 |
|---|---|
| `__mulsi3`、`__divsi3`、`__modsi3` | 无 M 扩展的 32 位 RISC-V |
| `__udivdi3`、`__umoddi3`、`__muldi3` | 32 位机器上的 64 位乘除 |
| `__ashldi3`、`__lshrdi3` | 32 位机器上的 64 位移位 |
| `__addsf3`、`__muldf3` | 软浮点 |

- `-nostdlib` 会去掉 libgcc → `undefined reference to __udivdi3`
- 解决：`-lgcc`；移植进自己的库（一生一芯 AM）；匹配 multilib

## 不提供的能力：软件模拟或禁用

- 南大 Project-N 整体不支持浮点
    - NEMU 无浮点部件；AM 中浮点运算是 UB
    - Nanos-lite 不保存浮点寄存器；newlib 按无浮点编译
- 需要实数：改用定点数库
- 运行时环境的设计取舍
    - 不提供的能力：要么编译器用软件模拟，要么规定不可用

## 运行时环境的兼容层

- 运行时环境 = 一组 API 的实现 → 可以换个底层再实现一遍
- PA 里的三个例子
    - AM native：`putch`→`putchar`，`halt`→`exit`，`heap`→共享内存 + `mmap`
    - Navy native：绕开 libos 和 newlib，直接链 glibc；`LD_PRELOAD` 重定向路径
    - libam：用 Navy 的运行时实现 AM，裸机程序跑在自制 OS 上
- 好处：先在 native 跑通，区分软件 bug 与硬件 bug

## Wine 与 WSL

| | 方向 | 做法 |
|---|---|---|
| Wine | Windows 程序 → Linux | 用 Linux 运行时实现 Win32 API，不模拟 CPU |
| WSL1 | Linux 程序 → Windows | 改内核，翻译 Linux 系统调用 |
| WSL2 | Linux 程序 → Windows | 放弃兼容层，轻量级虚拟机跑真 Linux 内核 |

- 接口越庞大，兼容越难做全
- Navy 的兼容层只要几百行：原理在小例子里看得清

## 小结：一层层的运行时环境

- 硬件实现 ISA
- AM 把 ISA 差异包装成统一 API
- klib / libc 在 API 之上提供库函数
- 操作系统为每个进程提供隔离的运行时环境
- 每一层都是下一层的用户、上一层的运行时环境
    - 接口不变，任何一层都可以替换
