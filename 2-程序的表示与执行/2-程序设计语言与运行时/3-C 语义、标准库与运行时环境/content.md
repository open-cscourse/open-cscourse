# C 语义、标准库与运行时环境

学 C 语言时，我们默认了三件事：语句按写下的顺序执行，`printf` 和 `malloc` “本来就有”，程序从 `main` 开始、在 `main` 返回时结束。这三件事都不是语言本身给的。第一件由 C 标准规定，但只对一台想象中的“抽象机”成立，编译器可以在不被察觉的范围内任意改写；第二件来自 C 标准库，它的一部分是纯计算，一部分要靠体系结构的调用约定实现，还有一部分只是在封装系统调用；第三件靠运行时环境：在 `main` 之前设栈、清零、准备参数、调用构造函数，在 `main` 之后冲刷缓冲区、调用退出处理函数，最后通过某种方式真正停下来。本小节依次讲这三层：C 程序的语义由什么定义、标准库怎么实现、一个 C 程序要跑起来最少需要什么。

本小节与前后几个小节的分工如下。C 的类型、指针、结构体等语法层面的内容见本节的“C 语言基础”小节，`malloc`/`free` 的实现见“内存管理与堆分配器”小节。可执行文件的格式、链接脚本、加载器、`ld.so` 和动态链接程序的第一条指令，见“编译链接与装载”节的“汇编、目标文件、链接与装载”小节。系统调用的陷入机制、内核侧的错误码约定，见“操作系统”节的“陷入与系统调用”小节；`execve` 构造初始栈、`environ` 的赋值、`exit` 与 `_exit` 的区别，见同节的“进程”小节；计算机复位后从固件到内核的引导，以及 AbstractMachine 各扩展的概览，见同节的“启动与裸机编程”小节。本小节只讲夹在它们中间的那一层：C 语言规范、C 库与 C 运行时（C runtime，CRT），重点放在宿主操作系统不存在时（裸机、自制处理器、模拟器）如何自己把它们搭起来。

## C 抽象机与未定义行为（The C abstract machine and undefined behavior）

C 程序可以看成一台状态机：状态是栈帧的列表加上全局变量，每执行一条语句就发生一次状态迁移，函数调用就是压入一个新栈帧（这一模型的完整推导见“操作系统”节的“操作系统概论”小节）。C 标准把这台状态机叫作**抽象机**（abstract machine）：标准对语义的全部描述都针对它，而且明确说与优化无关。标准的“实现”（implementation）则是编译器（含汇编器、链接器）加上运行时环境，二者合起来只需保证程序的**可观测行为**与抽象机一致，也就是对 `volatile` 对象的访问、程序结束时写进文件的内容、交互设备上输入输出的先后次序（C11 5.1.2.3 节第 6 段；C99 中对应第 5 段）。除此之外的一切都可以改写，编译优化正是在这一空间里进行的（见“编译链接与装载”节的“编译优化与后端”小节）。抽象机内部的先后关系用**副作用**（side effect：访问 `volatile` 对象、修改对象、修改文件，或调用做了这些事的函数）和**序列点**（sequence point）来刻画。两个求值之间如果有序列点，前者的值计算和副作用一定先于后者完成；完整表达式的结尾、`&&`/`||`/`?:`/逗号运算符的左操作数之后、函数调用进入函数体之前都是序列点。C11 把这套说法改写为更细的“前序于”（sequenced-before）关系，含义不变。不在任何序列点约束下的两个求值是“无序的”，因此 `f() + g()` 中两个函数的调用次序没有规定；如果在两个序列点之间对同一个标量对象做了两次修改（如 `i = i++`），或者修改它的同时又为别的目的读取它，程序就进入了未定义行为。

标准管不到的行为分四类，定义都在标准第 3 章，完整清单在附录 J：**未指定行为**（unspecified behavior）给出两种或更多可能，实现可以每次任选其一，例如函数实参的求值顺序；**实现定义行为**（implementation-defined behavior）是一种特殊的未指定行为，实现必须选定一种并写进文档，例如 `int` 的位宽、`char` 是否有符号、负数右移的结果，ABI 手册（见“指令集与汇编”节的“程序的机器级表示”小节）就是这类选择的主要载体；**区域特定行为**（locale-specific behavior）取决于国家、语言和文化习惯，例如扩展字符集、小数点符号，`LANGUAGE=zh_CN ls nonexist` 输出中文报错就是一例；**未定义行为**（undefined behavior，UB）是使用了不可移植或错误的程序构造、或者遇到错误数据，标准对其后果不施加任何要求，编译报错、运行时崩溃、静默算出垃圾值都算“符合标准”。UB 的存在有两个理由：其一是零开销，不必为每次访存、每次加法插入检查（Java、Python 选择了检查）；其二是兼容各种硬件，同一个操作在不同 ISA 上本来就有不同语义。整数运算是 UB 最集中的地方。有符号加法溢出时 RISC-V 回绕、x86 回绕并置 OF，MIPS 的 `add` 则会抛异常，标准无法统一，干脆规定为 UB。移位量为负或不小于位宽、把 1 移进符号位（如 32 位 `int` 的 `1 << 31`）是 UB。整数除以零也是 UB：x86 的除法指令触发异常，RISC-V 把结果定义为全 1，MIPS 的结果不可预测。`INT_MIN / -1` 和 `INT_MIN % -1` 是 UB，因为商无法表示；与此对照，无符号运算按模 $2^w$ 回绕，是有定义的。编译器会利用“程序没有 UB”这一前提做优化，必然溢出的表达式可能整段被删掉，溢出检查可能被折叠成常量；同一份代码换个编译器版本结果就可能变化，这类事故的根因往往是源程序原本就有 UB，并不是编译器出了错。实践上的应对是 `-fsanitize=undefined`（编译器在可疑运算处自动插入检查）、`-fwrapv`（让有符号溢出按回绕定义）、`-ftrapv`（让溢出陷入）。读未初始化的局部变量同样会得到不确定的值，由此产生的 bug 常常时有时无（Heisenbug），排除外部随机因素后，结果仍随运行而变的程序首先应怀疑有 UB。整数编码与溢出的位级细节见“信息表示与运算”节的“位、字节与整数”小节。

## C 标准库：输入输出、错误处理与长跳转（The C standard library）

### 标准库由什么组成

C 标准库（libc）是 ISO C 标准的一部分，它规定接口和行为，不规定实现。在类 Unix 系统上，我们日常用的 libc 还附带了 POSIX 规定的那部分接口（`unistd.h`、`fcntl.h`、`pthread.h` 等）。这两层的区别值得记住：`fopen`、`printf`、`malloc`、`setjmp` 是 ISO C 的，在 Windows 上也能用；`open`、`read`、`fork` 是 POSIX 的，只在类 Unix 系统上有保证。常见的实现有 GNU 的 glibc（功能最全、优化最多、历史包袱也最重）、musl（代码短小，适合阅读和单步调试）、newlib（面向嵌入式，对下层环境的要求极低）、Android 的 bionic，以及南大 ICS PA 与操作系统实验中由学生自己补全的 klib。

按实现方式，libc 的函数大致可以分成三类，每一类在裸机上的处境都不一样：

| 类别 | 例子 | 依赖什么 | 裸机上能否直接用 |
|---|---|---|---|
| 纯计算 | `memcpy`、`strlen`、`qsort`、`atoi`、`rand`、`sin` | 只依赖指令集 | 能，自己写一份即可 |
| 依赖 ISA/ABI | `va_arg`、`setjmp`/`longjmp`、`<stdint.h>` 里的类型 | 调用约定、寄存器结构、数据模型 | 能，但要么由编译器提供，要么用汇编写 |
| 封装操作系统 | `printf`/`fopen`（最终调用 `write`/`open`）、`malloc`（`brk`/`mmap`）、`exit`、`getenv`、`system` | 系统调用、进程环境 | 不能，必须由运行时环境提供替代 |

一个反复出现的结论是：libc 并不只是系统调用的薄封装。`strcpy`、`qsort` 根本不需要内核；`va_arg`、`setjmp` 这类函数则必须用机器级手段实现。也正因为 libc 把几乎所有与 ISA 和 ABI 相关的细节都挡在了下面，它之上的程序除极少数性能敏感的场合外不再需要任何机器相关的代码，C++ 标准库、各语言的解释器和虚拟机都建立在这一层抽象之上。

### 自己实现库函数：从 klib 说起

在自制的运行时环境里（见下一个主题），一开始没有任何库函数，`memcpy` 都要自己写。南大 ICS PA 的做法是把运行时环境拆成两半：与体系结构相关的部分放进 AM，与体系结构无关的部分放进 klib（kernel library）。`memcpy` 在任何 ISA 上都能用同一份 C 代码实现，放进 AM 只会让每个 ISA 各写一份重复代码。编写 klib 的过程就是逐个函数读手册（`man 3 strcpy`），按手册写出行为一致的实现。几个容易写错的地方：

- **`strcpy` 必须复制末尾的 `'\0'`**。漏掉它，目标字符串就和后面的内存连在一起，后续 `strlen` 会读出一个超长的字符串；如果目标缓冲区附近碰巧全是 0，程序又会“碰巧正确”，这种 bug 最难查。
- **`memcpy` 的源区间和目的区间不能重叠**，重叠时行为未定义；需要处理重叠时用 `memmove`。区别在于复制方向：

```c
void *memmove(void *dst, const void *src, size_t n) {
    unsigned char *d = dst;
    const unsigned char *s = src;
    if (d < s) {                 /* 目的在前：从前往后复制，不会踩到未读的源 */
        for (size_t i = 0; i < n; i++) d[i] = s[i];
    } else if (d > s) {          /* 目的在后：从后往前复制 */
        for (size_t i = n; i > 0; i--) d[i - 1] = s[i - 1];
    }
    return dst;
}
```

  严格说，比较两个不指向同一对象的指针在 C 里也是未定义的，libc 的实现者可以依赖自己平台上“地址就是整数”的事实，应用代码不应模仿。

- **`strncpy` 不保证以 `'\0'` 结尾**。源串不短于 `n` 时只复制 `n` 个字节、不补结束符；源串较短时又会把剩余部分全部填 0。它本来是为定长记录字段设计的，并不是“安全版 strcpy”。
- **`malloc` 返回的地址必须满足任何类型的对齐要求**（x86-64 和 RV64 上一般按 16 字节对齐）。klib 起步时可以只写一个“只分配不释放”的版本：维护一个指针 `addr`，初值为运行时环境给出的堆区起点 `heap.start`，每次分配把它对齐后向前推进 `size` 字节，`free` 什么都不做。对只跑一次就结束的测试程序，这完全够用；正经的分配器见“内存管理与堆分配器”小节。

还有一个只在独立环境中才会碰到的坑：**编译器自己会生成对库函数的调用**。结构体赋值、大数组初始化、一段被识别为复制或清零的循环，都可能被编译成对 `memcpy` 或 `memset` 的调用；GCC 还会把 `printf("hi\n")` 改写成 `puts("hi")`。GCC 的文档明确要求，即使在独立环境中，也必须提供 `memcpy`、`memmove`、`memset`、`memcmp` 这四个函数。所以 klib 里这几个函数必须先写对，而 `-fno-builtin` 可以禁止编译器做“认出库函数并替换”这一类变换。

### 格式化输出与可变参数

`printf` 是 klib 里最大的一个函数，也是理解可变参数的最好入口。先看接口族：`printf(fmt, ...)` 写到 `stdout`，`fprintf(f, fmt, ...)` 写到任意流，`sprintf(buf, fmt, ...)` 写进内存，`snprintf(buf, n, fmt, ...)` 写进内存但最多 `n` 个字节（返回值是“本应写出的长度”，可以据此判断是否截断）。它们的核心逻辑完全相同，只是输出的去向不同，所以合理的实现只有一份格式化代码，其余都是外壳。PA 在要求实现 `printf` 时特意提醒不要复制粘贴 `sprintf` 的代码，原因就在这里。glibc 和 musl 都以 `vfprintf(FILE *, const char *, va_list)` 为核心；klib 里常见的结构是以 `vsnprintf` 为核心，`printf` 先格式化到一块局部缓冲区，再逐字符调用运行时环境提供的 `putch`。

把剩余参数传给核心函数要靠 `<stdarg.h>`：

```c
int printf(const char *fmt, ...) {
    char buf[256];
    va_list ap;
    va_start(ap, fmt);          /* ap 指向 fmt 之后的第一个参数 */
    int n = vsnprintf(buf, sizeof(buf), fmt, ap);
    va_end(ap);
    for (char *p = buf; *p; p++) putch(*p);
    return n;
}
```

在核心函数里，每遇到一个 `%d` 就 `va_arg(ap, int)` 取一个 `int`，遇到 `%s` 就取一个 `char *`。这里有两条规则必须记住。第一，**可变参数会经历默认实参提升**：`char` 和 `short` 被提升成 `int`，`float` 被提升成 `double`，因此 `va_arg(ap, char)` 和 `va_arg(ap, float)` 都是错的。第二，**格式串与实参类型必须一致**，用 `%d` 去取一个 `long`、用 `%s` 去取一个整数都是未定义行为，`printf` 无从检查，所以 GCC 提供了 `__attribute__((format(printf, 1, 2)))` 让编译器替你核对。

把整数转成十进制串时还藏着一个 UB：常见写法是“若为负数则输出负号并取相反数”，但 `-INT_MIN` 溢出。正确的做法是先转成无符号数再处理：

```c
static char *utoa_rev(char *p, unsigned long v) {   /* 倒序写出数字 */
    do { *p++ = '0' + v % 10; v /= 10; } while (v);
    return p;
}
/* %d 的处理：x 为 int */
unsigned long u = x < 0 ? -(unsigned long)x : (unsigned long)x;
```

无符号取负按模 $2^w$ 计算，结果有定义，对 `INT_MIN` 也成立。

`va_list` 到底是什么，取决于 ABI。在 32 位 x86（cdecl 调用约定）上，所有参数依次压在栈上，构成一个“数组”，于是有一种流传很广的写法：

```c
int printf(const char *fmt, ...) {
    int *args = (int *)&fmt + 1;   /* 只在 i386 上碰巧可用 */
    ...
}
```

它同时依赖两个假设：参数在栈上连续排列，`int` 与指针一样长。到了 x86-64，两个假设都不成立：前 6 个整数参数在寄存器里，`int` 是 4 字节而指针是 8 字节。在 RISC-V 和 AArch64 上同样不成立。System V x86-64 ABI 的 `va_list` 是一个结构体：

| 字段 | 含义 |
|---|---|
| `gp_offset` | 下一个整数参数在寄存器保存区中的偏移 |
| `fp_offset` | 下一个浮点参数在寄存器保存区中的偏移 |
| `overflow_arg_area` | 寄存器用完之后，栈上下一个参数的地址 |
| `reg_save_area` | 寄存器保存区的起始地址 |

可变参数函数的序言把 6 个整数参数寄存器和 8 个向量寄存器全部存进栈上的保存区（共 176 字节），`va_arg` 先看对应的偏移是否越界，没越界就从保存区取，越界了就从 `overflow_arg_area` 取并后移。调用者还要在 `%al` 里告诉被调用者用了几个向量寄存器，免得被调用者白白保存。RISC-V 的设计简单得多：`va_list` 就是一个指针，可变参数函数的序言把 `a0`–`a7` 中属于可变部分的寄存器存到栈上、紧挨在调用者传入的栈参数下方，于是所有可变参数在内存里重新连成了一个数组，`va_arg` 只是指针加法。为此 RISC-V 的调用约定还规定：可变参数中按 $2\times$XLEN 对齐的类型（如 RV32 上的 `double`、`long long`）要放在编号为偶数的寄存器对里，保证存到栈上后对齐正确。无论哪一种，`<stdarg.h>` 的这几个宏在 GCC 里最终都展开成 `__builtin_va_start`、`__builtin_va_arg` 这类内建函数，由编译器按目标 ABI 生成代码，所以它是独立环境中也能用的头文件。

### 标准输入输出与缓冲

`<stdio.h>` 的抽象是**流**（stream），类型是 `FILE *`。一个流就是“一个文件描述符加一块用户态缓冲区”，再加几个状态位。用 gdb 执行 `p *stdout` 就能看到 glibc 里 `FILE` 的真身：`_fileno` 是描述符，`_IO_buf_base`/`_IO_buf_end` 是缓冲区边界，`_IO_write_base`/`_IO_write_ptr` 标出已写入但还没交给内核的那一段。去掉细节，可以用一个极简版本说明机制：

```c
typedef struct {
    int fd;
    int mode;            /* _IOFBF 全缓冲 / _IOLBF 行缓冲 / _IONBF 无缓冲 */
    char *buf; size_t cap, len;
    int err, eof;        /* ferror / feof 查询的标志 */
} MyFILE;

int my_fflush(MyFILE *f) {
    size_t off = 0;
    while (off < f->len) {                  /* write 可能只写出一部分 */
        ssize_t n = write(f->fd, f->buf + off, f->len - off);
        if (n < 0) { f->err = 1; return EOF; }
        off += n;
    }
    f->len = 0;
    return 0;
}

int my_putc(int c, MyFILE *f) {
    if (f->mode == _IONBF) { char ch = c; return write(f->fd, &ch, 1) == 1 ? c : EOF; }
    f->buf[f->len++] = c;
    if (f->len == f->cap || (f->mode == _IOLBF && c == '\n'))
        if (my_fflush(f) == EOF) return EOF;
    return (unsigned char)c;
}
```

缓冲的目的是**批处理**（batching）：一次系统调用要陷入内核，开销在上万个时钟周期的量级，一个 1024 字节的缓冲区就能把 1024 次 `write` 合成 1 次。用 `strace` 跑一个连续调用六次 `printf` 各输出一个字符的程序，只能看到一次 `write(1, "hello\n", 6)`（这个实验在“操作系统”节的“文件系统接口与实现”小节里做过）。读方向同理：`getc` 第一次调用时 `read` 一整块进缓冲区，之后从缓冲区一个字节一个字节地取，取空了再读。CS162 用一个对比把可见性说得很清楚：`printf("Beginning of line "); sleep(10); printf("and end of line\n");` 会在 10 秒后一次性打出整行，而换成两次 `write` 时前半句立刻出现。

三种缓冲模式的规则是：

| 模式 | 何时真正写出 | 默认用在哪里 |
|---|---|---|
| 全缓冲 `_IOFBF` | 缓冲区满、`fflush`、`fclose`、`exit` 或从 `main` 返回 | 普通文件；被重定向到文件或管道的 `stdout` |
| 行缓冲 `_IOLBF` | 以上情况，再加遇到 `'\n'` | 连着终端的 `stdout` |
| 无缓冲 `_IONBF` | 每次调用都立即写出 | `stderr` |

`setvbuf(f, buf, mode, size)` 可以在流上第一次读写之前改变模式，`setbuf(f, NULL)` 是关掉缓冲的简写。C 标准对交互设备的要求就体现在这张表里：前面提到的“可观测行为”第三条，意图正是让无缓冲或行缓冲的输出尽早出现，保证提示语先于等待输入出现。glibc 还会在从行缓冲的 `stdin` 读取前自动冲刷 `stdout`，所以 `printf("name: "); scanf(...)` 这种没有换行的提示也能先显示。

这张表解释了一串常见现象：调试时 `printf` 要加 `\n`，否则程序崩溃时输出还躺在缓冲区里，一个字也看不到；`./a.out` 和 `./a.out | cat` 输出的时机可能不同，因为后者的 `stdout` 变成了全缓冲；在 `fork` 之前缓冲区里还有残留数据时，父子进程各带一份副本，最终打印两遍（“操作系统”节的“进程”小节详细演示了这一点）；向管道持续输出的程序如果不主动 `fflush`，读端可能长时间收不到任何数据。

缓冲区本身也需要内存，这把 stdio 和运行时环境联系了起来。南大 PA 中的 newlib 在第一次 `printf` 时会调用 `malloc` 为 `stdout` 申请缓冲区，而 `malloc` 又要通过 `sbrk` 向操作系统要堆空间。如果运行时环境的 `_sbrk` 总是返回失败，newlib 就退化为逐字符调用 `write`，用 `strace` 能看到一长串单字节输出；如果在 `_sbrk` 里用 `printf` 打调试信息，又会触发 `malloc`，再次进入 `_sbrk`，形成无限递归。正确的调试方法是先用 `sprintf` 格式化到局部数组，再直接调用底层的 `_write`。

读写时还有几个容易用错的接口细节。`getc`/`fgetc` 返回 `int` 而不是 `char`：正常字节以 `unsigned char` 的值返回（0 到 255），文件结束或出错返回 `EOF`（通常是 $-1$），把返回值存进 `char` 会让值为 `0xFF` 的字节和 `EOF` 混在一起。`feof` 只有在一次读操作**已经**因为到达文件末尾而失败之后才为真，所以 `while (!feof(f)) { c = getc(f); ... }` 会多处理一次 `EOF`；正确写法是直接检查读函数的返回值，读失败后再用 `feof`/`ferror` 区分是到了末尾还是出了错。`gets` 无法限制读入长度，已经从 C11 中删除，应使用 `fgets`。

最后是选择问题。stdio 的优点是省系统调用、自动处理短计数（short count，`read`/`write` 实际传输的字节数少于请求数）；缺点是拿不到文件元数据，不是异步信号安全的（不能在信号处理函数里用，见“操作系统”节的“信号与作业控制”小节），并且在网络套接字上与流的一些规则相冲突：流设计时假定可以回退和重新定位，而网络连接上已经读走的字节无法退回。经验规则是：普通文件用 stdio；信号处理函数里用 `write` 等原始系统调用；套接字上用专门为短计数设计的中间层，例如 CS:APP 的 RIO 包（`rio_readn`/`rio_writen` 在遇到短计数时自动重试直到完成，带缓冲的 `rio_readlineb` 按行读取，Proxy Lab 直接使用它），或者 libevent、libuv 这类事件库。

### 错误码、errno 与 perror

几乎每个与外界打交道的库函数都可能失败。Unix 的约定是：失败时返回一个特殊值（多数返回 $-1$，返回指针的返回 `NULL`），并把具体原因写进 `errno`。内核侧是怎么把负的错误码变成 `errno` 的，见“操作系统”节的“陷入与系统调用”小节；这里讲 libc 一侧的语义。

- **`errno` 是什么**。ISO C 只规定 `errno` 是一个展开为 `int` 左值的宏，并且只定义了三个错误码：`EDOM`（数学函数定义域错误）、`ERANGE`（结果超出表示范围）、`EILSEQ`（非法的多字节字符序列）。`ENOENT`、`EACCES`、`EINTR` 这些都是 POSIX 加的。在多线程程序里，`errno` 必须每个线程一份，C11 也规定它具有线程存储期，所以 glibc 把它定义成 `(*__errno_location())`，每个线程取到的是自己线程局部存储里的那个整数。
- **只在失败之后才有意义**。库函数成功时不保证保持 `errno` 不变（成功的调用内部可能先失败再重试），任何库函数也都不会把它清零。因此正确的用法是先检查返回值、确认失败后立即读 `errno`，中间不能再调用别的库函数。对 `strtol` 这种无法用返回值区分出错的函数，要在调用前手动执行 `errno = 0`，调用后再检查它是否变成了 `ERANGE`。
- **把错误码翻译成文字**。`strerror(errnum)` 返回描述字符串；`perror(s)` 向 `stderr` 打印 `s: 描述\n`。BSD 和 glibc 还提供 `err(3)` 一族：`err(1, "open %s", path)` 打印 `程序名: open 路径: No such file or directory` 后以状态 1 退出，`warn` 只打印不退出，`errx`/`warnx` 不附加 `errno` 的描述；GNU 的 `error(3)` 功能类似。

终端上反复出现的 "No such file or directory" 不是巧合：`gcc`、`ls`、`cat` 都是把 `ENOENT` 交给 `strerror` 或 `perror` 得到的同一段文字，每个系统调用的手册在 ERRORS 一节里精确规定了它可能返回哪些错误码，所以你自己的程序也能打出一模一样的报错。设置 `LANGUAGE=zh_CN` 后这段文字变成中文，这又是一个区域特定行为的例子。

`errno` 机制有两处设计上的不便，后来的接口都绕开了它。一是信号处理函数里调用的系统调用会改写 `errno`，主流程刚失败还没来得及读，`errno` 就被换掉了，所以处理函数要在入口保存、出口恢复（见“信号与作业控制”小节）。二是全局（哪怕是线程局部的）状态与返回值分离，容易漏检查，因此 POSIX 线程库的函数改为直接把错误码作为返回值，成功返回 0（见“并发与并行编程”节的“并行计算与线程基础”小节）。

### setjmp 与 longjmp：非局部跳转

C 的 `goto` 只能在函数内部跳转，`return` 只能回到直接调用者。`<setjmp.h>` 提供了跨越多层函数调用的控制转移：

```c
int  setjmp(jmp_buf env);           /* 记录当前位置，直接调用时返回 0 */
void longjmp(jmp_buf env, int val); /* 回到 env 记录的位置，让那次 setjmp 再“返回”一次 val */
```

`setjmp` 只调用一次，却可能返回多次：第一次是正常返回，返回 0；之后每次有人对同一个 `env` 调用 `longjmp`，执行流都会回到 `setjmp` 的返回点，这次的返回值是 `val`（如果传入 0，则返回 1，以便与第一次返回区分）。`longjmp` 本身永不返回。

最典型的用途是从深层调用中直接返回，用于错误处理：

```c
static jmp_buf on_error;

static void parse_number(const char *s) {
    if (!isdigit((unsigned char)*s)) longjmp(on_error, 2);  /* 不论嵌套多深 */
    ...
}

int main(void) {
    switch (setjmp(on_error)) {
    case 0:  parse_file("input.txt"); puts("ok"); break;  /* 正常路径 */
    case 1:  puts("I/O error");                    break;  /* 由 longjmp(on_error, 1) 到达 */
    case 2:  puts("syntax error");                 break;
    }
}
```

南大 ICS PA 2016 版的模拟器用的是同一个思路：执行指令的过程中，页表查询、指令译码等任何一层发现需要抛出异常，就调用 `raise_intr`，后者设置好异常入口后直接 `longjmp` 回 `cpu_exec` 主循环里的 `setjmp` 处，接着从异常处理程序的第一条指令执行，不必在每一层调用里都检查并返回错误。

**语义：在栈帧列表上做标记**。用本小节开头的状态机模型可以把它说得很精确：程序状态是一个栈帧列表。`setjmp(buf)` 在 `buf` 中记下当前列表的深度和栈顶帧的 PC，并让本次调用返回 0；`longjmp(buf, x)` 把栈帧列表截回到记下的深度，把栈顶帧的 PC 恢复成记下的值，并让那次 `setjmp` 的返回值变成 `x`（`x` 为 0 时用 1）。这个模型立刻说明了最重要的限制：**只能跳回一个还没有返回的函数**。调用 `setjmp` 的函数一旦返回，它的栈帧就不复存在，`buf` 记下的深度指向的位置可能已被别的函数占用，此时 `longjmp` 是未定义行为。CS:APP 把这一点概括为“非局部跳转仍然受栈纪律约束”。

**实现：保存被调用者保存寄存器**。在机器层面，“栈帧列表的深度”就是栈指针，“栈顶帧的 PC”就是 `setjmp` 的返回地址。还需要保存哪些寄存器？调用约定已经给出答案：`setjmp` 是一次普通的函数调用，调用者保存的寄存器（RISC-V 的 `t*`、`a*`，x86-64 的 `rax`、`rdi`、`r10` 等）在调用前后本来就不保证不变，编译器不会在它们里面留下跨越调用还要用的值；需要保存的只是被调用者保存寄存器（“程序的机器级表示”小节讲过这两类寄存器）。所以 RV64 上的 `jmp_buf` 只需容纳 `ra`、`sp` 和 `s0`–`s11` 共 14 个寄存器（若使用硬件浮点，再加 `fs0`–`fs11`）：

```asm
# a0 = jmp_buf 的地址
setjmp:
    sd   ra,  0(a0)
    sd   sp,  8(a0)
    sd   s0, 16(a0)
    sd   s1, 24(a0)
    # ... s2 至 s10 依次存到 32(a0) 至 96(a0)
    sd   s11, 104(a0)
    li   a0, 0          # 第一次返回 0
    ret

# a0 = jmp_buf 的地址，a1 = val
longjmp:
    ld   ra,  0(a0)
    ld   sp,  8(a0)
    ld   s0, 16(a0)
    # ... 依次恢复 s1 至 s11
    seqz a0, a1         # a0 = (val == 0)
    add  a0, a0, a1     # val 为 0 时返回 1，否则返回 val
    ret                 # 跳到 setjmp 的返回地址
```

`longjmp` 最后的 `ret` 跳到的是当年 `setjmp` 的调用者，此时 `sp` 和所有被调用者保存寄存器都已恢复成当时的样子，从调用者的角度看，就像 `setjmp` 刚刚返回了一次。x86-64 上同理，保存 `rbx`、`rbp`、`r12`–`r15`、`rsp` 和返回地址。南大 ICS 2020 版 Lab2 要求用内联汇编在 x86-64 上实现 `asm_setjmp`/`asm_longjmp`；南大操作系统课的一个调试技巧也基于这一点：在 `setjmp` 之前给所有寄存器写入特征值，在 `longjmp` 之前再写一遍，用 gdb 观察哪些寄存器被恢复了。被恢复的就是被调用者保存寄存器，没被恢复的就是调用者保存（或者说“会被调用破坏的”）寄存器，于是连一个不熟悉的平台（如 AArch64）的调用约定都能用这种方法反推出来。

**由实现推出的使用规则**。既然只恢复寄存器、不恢复内存，就有以下规则：

1. 在调用 `setjmp` 的函数里，如果一个非 `volatile` 的局部变量在 `setjmp` 之后、`longjmp` 之前被修改过，那么 `longjmp` 回来之后它的值是不确定的（C11 7.13.2.1）。原因是编译器可能把它放在被调用者保存寄存器里，`longjmp` 会把它恢复成 `setjmp` 时的旧值；也可能放在栈上，这时看到的是新值。下面的程序在 `-O0` 下通常打印 0、1、2 后结束，在 `-O2` 下却可能无休止地打印 0（`n` 被放在寄存器里，每次都被恢复成 0），把 `n` 声明为 `volatile int` 才能得到确定的结果：

    ```c
    jmp_buf b;
    int main(void) {
        int n = 0;                       /* 应声明为 volatile int */
        if (setjmp(b) < 3) {
            printf("%d\n", n);
            n++;
            longjmp(b, n);
        }
    }
    ```

    这里 `n` 先输出再递增，第一次 `longjmp(b, 1)` 让 `setjmp` 返回 1，依此类推，直到返回 3 时退出。南大操作系统课 M2 实验讲义里的 `setjmp` 示例也是在 `setjmp` 之后修改一个非 `volatile` 局部变量，读者自己实验时应当注意这一点。

2. 标准只允许 `setjmp` 出现在几种简单上下文中：`if`/`switch`/`while` 的整个控制表达式、与整数常量比较、取逻辑非（这两种情况下结果都必须是整个控制表达式），或者单独成为一个表达式语句。`x = setjmp(b);` 这样的赋值严格说并不合法。原因是 `setjmp` “返回两次”，编译器对它周围的代码不能做普通的优化，标准干脆限制它的用法。

3. `longjmp` 跳过的那些栈帧不会执行任何清理代码。它们 `malloc` 的内存、打开的文件、持有的锁都不会释放；在 C++ 中跳过有非平凡析构函数的对象是未定义行为，C++ 要用异常而不是 `longjmp`。在多线程程序里，持锁跳走会导致之后的死锁（见“并发与并行编程”节的“互斥与锁”小节）。

4. 是否同时保存和恢复信号屏蔽字，标准没有规定。POSIX 为此提供了 `sigsetjmp(env, savemask)`/`siglongjmp`：`savemask` 非 0 时连同屏蔽字一起保存。这在信号处理函数中跳出时很重要。进入处理函数时，内核会自动屏蔽当前信号，如果用普通 `longjmp` 跳出且没有恢复屏蔽字，这个信号就一直被屏蔽了。CS:APP 的“按 Ctrl-C 重启”程序正是用 `sigsetjmp` 在主循环开头打标记、在 `SIGINT` 处理函数中 `siglongjmp` 回去。

**`setjmp` 作为上下文切换的原料**。`jmp_buf` 本质上是一个“轻量级的寄存器快照”，所以它常被用来实现协程：每个协程有一个 `jmp_buf`，`yield` 时先 `setjmp` 保存自己，再 `longjmp` 到另一个协程保存的位置。之所以只保存被调用者保存寄存器就够了，原因还是 `yield` 本身是一次函数调用，编译器已经替我们把调用者保存寄存器处理好了。唯一做不到的是创建新协程时切换到一个全新的栈，这一步必须用几行内联汇编完成。glibc 的 `longjmp` 在开启 `_FORTIFY_SOURCE` 时还会检查栈指针是否“往回跳”，看到跳到另一个栈上会误报为栈溢出攻击，所以实验框架里要用 `-U_FORTIFY_SOURCE` 关掉它。协程的完整实现见“并发与并行编程”节的“协程与 Go 并发模式”，内核里上下文切换的做法见“操作系统”节的“线程与上下文切换”小节。

## 运行时环境与程序启动（Runtime environments and program startup）

### 运行时环境：程序跑起来需要什么

一个程序被编译成指令序列之后，还不能自己跑起来。它需要有人把它放进内存，有人在它开始前准备好栈和参数，它需要调用的 `printf`、`malloc` 要有人实现，它结束时要有地方可去。这些支持统称为**运行时环境**（runtime environment，也叫 runtime system）。广义上，凡是支撑程序运行、而又不在程序自身代码里的东西都属于运行时环境：加载器、C 运行时启动代码、标准库、动态链接器，甚至操作系统内核。

从最简单的情形想起：运行一个程序最少需要什么？南大 ICS PA 给出的答案只有三样：

1. **一块内存**，程序的指令和数据放在里面，PC 指向第一条指令，处理器就会一直执行下去。
2. **一种结束的方式**。处理器自己永远不会停，所以必须提供一个“结束运行”的约定。在 PA 的模拟器 NEMU 里，这是一条人为加入的 `nemu_trap` 指令；在 QEMU 的 `virt` 机器上，是往一个特殊地址写入一个特殊值；在 Linux 上，是 `exit` 系统调用。
3. **正确实现的指令**，即一个能工作的处理器。

只靠这三样，就足以运行任何纯计算程序，理论上可计算的问题都能在上面解决。这正好对应图灵机的能力，所以 PA 把这一层叫作 TRM（Turing Machine）。程序再复杂一点，需求就逐层增加：要打印信息，就要有字符输出；要动态分配内存，就要知道哪段内存可以自由使用；要和用户交互，就要有输入设备和时钟；要运行操作系统，就要有中断、上下文切换和虚拟内存。每一种需求都对应一层运行时支持，从程序的需求一路往下对应到硬件：

| 程序的需求 | 运行库提供 | 抽象机器 API 提供 | ISA 层面 | 硬件 |
|---|---|---|---|---|
| 计算 | 无（编译器直接翻译成指令） | 无 | 指令 | 处理器 |
| 动态内存 | `malloc`/`free` | 堆区的起止地址 `heap` | 物理地址空间 | 内存 |
| 结束运行 | `exit` | `halt(code)` | 某条约定的特殊指令或写某个地址 | 模拟器监控程序或电源控制 |
| 打印信息 | `printf` | `putch(ch)` | I/O 指令或内存映射 I/O | 串口 |

### 把运行时环境做成库：从 n×m 到 n+m

运行时环境的实现必然与具体平台相关：NEMU 上结束程序靠 `nemu_trap`，换成自己用 Verilog 写的处理器可能是另一条指令，换到 QEMU 上又是另一种做法。如果每个程序都直接写这些平台相关的代码，$n$ 个程序在 $m$ 个平台上运行就要维护 $n \times m$ 份代码。解决办法是抽象：定义一个与平台无关的接口，例如 `void halt(int code)`，所有程序只调用它，每个平台各自实现一次。于是只需维护 $n + m$ 份代码，程序与平台解耦了。

这也是运行时环境最普遍的存在形式：**库**。把程序运行所需的公共能力抽象成 API，每个平台实现这组 API，就等于为这个平台提供了运行时环境。南大的 AbstractMachine（AM）就是按这一思路设计的裸机运行时库。它按计算机发展的历史顺序把程序对机器的需求分成五组：TRM（计算）、IOE（输入输出）、CTE（上下文与中断）、VME（虚拟内存）、MPE（多处理器），各组 API 的含义见“操作系统”节的“启动与裸机编程”小节。PA 的整条主线就是沿着这五组逐步推进：先在模拟器里实现某种硬件能力，再在 AM 里把它包装成运行时环境，最后在其上运行更复杂的程序（打字游戏、红白机模拟器、仙剑奇侠传）。

TRM 这一层的接口小得惊人，只有四样：

```c
extern Area heap;               /* 堆区 [heap.start, heap.end)，由平台在 main 之前确定 */
void putch(char ch);            /* 向调试终端输出一个字符 */
void halt(int code) __attribute__((noreturn));   /* 终止整台机器 */
void _trm_init(void);           /* 平台初始化，随后调用 main */
```

`putch` 放在 TRM 而不是 IOE 里，是一个务实的选择。可计算理论里的图灵机不需要输出，但一台连一个字符都打不出来的机器几乎无法调试，所以 AM 让最基础的一层就具备输出能力。`halt` 在 NEMU 上展开为一句内联汇编：以 RISC-V 为例是 `mv a0, %0; ebreak`，把退出码放进 `a0`，再执行模拟器约定的那条陷入指令；在 QEMU 上是让虚拟机退出；在 Linux 上的 native 实现里就是 `exit(code)`。AM 规范还写明了 `main` 开始执行时机器所处的**初始状态**：代码和静态数据的内容与二进制文件一致，堆区可用，栈至少有若干 KiB 的余量，访问其他内存是未定义行为；运行时可以通过 `mainargs` 向 `main` 传一个字符串参数。

架构无关的部分放在 klib 里。`printf` 用 TRM 的 `putch` 逐字符输出，`malloc` 从 TRM 的 `heap` 中切出内存，二者都不需要知道自己运行在哪个平台上。所以在 AM 之上写程序，可用的“标准库”是 klib，而不是系统的 glibc。

### 宿主环境与独立环境

C 标准本身就区分两种执行环境（C11 5.1.2）：

- **宿主环境**（hosted environment）：程序在操作系统的帮助下运行。启动时调用的函数名为 `main`，它的两种合法形式 `int main(void)` 和 `int main(int argc, char *argv[])` 都由标准规定；`argv[0]` 是程序名，`argv[1]` 到 `argv[argc-1]` 是命令行参数（这就是“命令行参数等于 `main` 的参数”的出处）；从 `main` 返回等价于以返回值调用 `exit`；全部标准库都可用。Linux 上的普通程序就运行在宿主环境中。
- **独立环境**（freestanding environment）：程序在没有操作系统的情况下运行。启动时调用哪个函数、它是什么类型，都由实现定义；程序结束会产生什么效果，也由实现定义；除少数头文件外，标准库是否提供也由实现定义。操作系统内核、裸机固件、跑在自己设计的处理器上的程序，都运行在独立环境中。

独立环境中保证可用的只有那些不需要操作系统、只描述“这台机器和这个 ABI 是什么样子”的头文件。C11 列出的是 `<float.h>`、`<iso646.h>`、`<limits.h>`、`<stdalign.h>`、`<stdarg.h>`、`<stdbool.h>`、`<stddef.h>`、`<stdint.h>`、`<stdnoreturn.h>`。这些头文件只包含类型、宏和常量（如 `int32_t`、`INT_MAX`、`offsetof`、`va_arg`），由编译器随附，不需要任何库代码。宏 `__STDC_HOSTED__` 在宿主实现中为 1、在独立实现中为 0。这也回答了一个常见的疑问：裸机程序 `#include <stdio.h>` 能通过编译（头文件里只有声明），却在链接时找不到 `printf` 的实现；而 `#include <stdint.h>` 和 `<stdarg.h>` 却能正常工作。

GCC 中与此有关的几个选项经常一起出现，含义各不相同：

| 选项 | 作用 |
|---|---|
| `-ffreestanding` | 告诉编译器目标是独立环境：不假定 `main` 有特殊含义，不假定标准库函数有标准语义（隐含 `-fno-builtin`） |
| `-fno-builtin` | 不把 `memcpy`、`printf` 等识别为内建函数，不做替换和内联展开 |
| `-nostartfiles` | 链接时不加入 `crt1.o`、`crti.o`、`crtbegin.o` 等启动文件 |
| `-nodefaultlibs` | 链接时不加入默认库（libc、libgcc 等） |
| `-nostdlib` | 以上两者之和：既不要启动文件也不要默认库；注意这也去掉了 libgcc，需要时要手动加 `-lgcc` |
| `-static` | 静态链接，不依赖动态链接器 |

### 最小程序：没有 libc 时从哪里开始

先在 Linux 上看一个不链接任何库的程序。链接器默认的入口符号是 `_start` 而不是 `main`，所以我们可以自己定义 `_start`：

```c
/* gcc -static -nostdlib -ffreestanding -O2 min.c -o min */
void _start(void) {
    asm volatile("mov $60, %eax\n"     /* SYS_exit */
                 "xor %edi, %edi\n"    /* status = 0 */
                 "syscall");
}
```

这个程序没有 `main`，也没有 libc，它只做一件事：通过 `exit` 系统调用结束自己。为什么一定要有这个系统调用？因为程序自己停不下来，ISA 里没有“关机”指令，如果 `_start` 末尾没有退出调用，PC 会继续滑到后面的随机字节上执行（详见“操作系统概论”小节）。有了这个最小程序，就可以用 `strace` 或 gdb 的 `starti`（停在第一条指令）验证两件事：程序确实从 `_start` 开始执行，而一个普通的 C 程序在到达 `main` 之前已经执行了相当多的代码。

用 C 写 `_start` 有一个隐患：它的栈对齐和普通函数不同。x86-64 的 System V ABI 规定进程入口处 `%rsp` 指向 `argc`、并按 16 字节对齐；而一个普通 C 函数被 `call` 进入时，栈顶多了 8 字节的返回地址，编译器按“`%rsp + 8` 是 16 的倍数”生成代码。用 C 写的 `_start` 被直接跳入而不是被调用，对齐差了 8 字节，如果它再调用一个使用 SSE 对齐访存指令的函数（`printf` 就是），程序会莫名其妙地崩溃。所以真正的 `_start` 总是用汇编写，第一件事就是把栈指针对齐。

再看独立环境。一生一芯讲义里的例子是在 QEMU 的 RISC-V `virt` 机器上运行一个裸机程序：

```c
/* riscv64-linux-gnu-gcc -ffreestanding -nostdlib -Wl,-Ttext=0x80000000 -O2 a.c
   qemu-system-riscv64 -nographic -M virt -bios none -kernel a.out */
#include <stdint.h>
void _start(void) {
    volatile uint8_t *uart = (uint8_t *)0x10000000;     /* virt 机器的串口 */
    *uart = 'A';
    volatile uint32_t *finisher = (uint32_t *)0x100000; /* 测试用的退出设备 */
    *finisher = 0x5555;                                 /* 约定的“通过”暗号 */
}
```

这里每一个常数都是“实现定义”的具体体现：程序从 `_start` 开始，是因为链接器把它当作入口、QEMU 把 PC 设到了 0x80000000；输出靠向 `virt` 机器的串口地址写字节；结束靠向一个专门的测试设备写入约定值，这正是标准所说的“独立环境中程序结束的效果由实现定义”。这个程序之所以能用 C 写 `_start`，是因为在 `-O2` 下它没有用到栈；只要多一次函数调用或者一个局部数组，未初始化的 `sp` 就会让它写坏内存。所以下一步必须有一段汇编来建栈。

### C 运行时启动代码：crt0

在 `_start` 和 `main` 之间做准备工作的那段代码，叫 **C 运行时启动代码**，惯称 crt0（C RunTime，0 表示“最开始”）。它的工作随环境而定，但骨架是固定的：

1. **建立栈**：把栈指针设为一个约定的地址并对齐。在此之前任何函数调用都没有意义。
2. **建立全局指针**（RISC-V 特有）：把 `gp` 设为链接器给出的 `__global_pointer$`，以便链接器松弛后的 `gp` 相对寻址能工作（松弛见“汇编、目标文件、链接与装载”小节）。设置 `gp` 的这条指令本身必须用 `.option norelax` 包起来，否则它会被松弛成依赖 `gp` 自身的形式。
3. **准备数据段**：把 `.bss` 清零；如果 `.data` 的加载地址和运行地址不同（存在 ROM/Flash 中、运行在 SRAM 中），把它从加载地址复制到运行地址。这两步在有操作系统时由加载器完成，在裸机上只能由 crt0 自己做。
4. **准备参数和环境**：从初始栈或约定的寄存器中取出 `argc`、`argv`、`envp`，并给全局变量 `environ` 赋值。
5. **运行初始化函数**：调用全局构造函数等（见下文）。
6. **调用 `main`**，并把它的返回值交给 `exit`（宿主环境）或 `halt`（裸机）。

一个面向裸机 RISC-V 的最小 crt0 可以这样写（符号名由链接脚本定义）：

```asm
    .section .text.entry       # 链接脚本把这一节放在镜像最前面
    .globl _start
_start:
    .option push
    .option norelax
    la    gp, __global_pointer$
    .option pop
    la    sp, _stack_top       # 1. 建栈
    la    t0, _bss_start       # 3. 清零 .bss
    la    t1, _bss_end
1:  bgeu  t0, t1, 2f
    sd    zero, 0(t0)
    addi  t0, t0, 8
    j     1b
2:  call  _trm_init            # 进入 C：初始化、调用 main、halt
```

对应的 C 部分只有几行：

```c
extern int main(const char *args);
static const char mainargs[] = MAINARGS;   /* 由构建系统写入 */

void _trm_init(void) {
    int ret = main(mainargs);
    halt(ret);
}
```

AM 在 NEMU 上的真实入口比这还要简单：`start.S` 只设置栈顶，然后跳转到 `_trm_init`；`_trm_init` 调用 `main`，返回后调用 `halt`。链接脚本保证 `start.S` 里专门定义的那一节位于 `.text` 的最前面，所以无论链接进来多少目标文件，镜像的第一条指令总是入口代码。PULP 平台的情况也类似：完整的 PULP-SDK 带有各种驱动和复杂的构建系统，而另一个精简的裸机运行时 pulp-runtime 只做“从 crt0 到 `main`”所需的最少初始化，外设驱动只有一个串口。在嵌入式领域，“启动代码加链接脚本加一个串口驱动”就是一个裸机运行时的标准起点。

有操作系统时，crt0 的工作分给了好几方。以 Linux 上的 glibc 为例，用 `gcc -v` 可以看到链接命令里多出了 `crt1.o`、`crti.o`、`crtbegin.o`、`crtend.o`、`crtn.o`。`crt1.o` 提供 `_start`，它在 x86-64 上只有十来条指令：把 `%rbp` 清零以标记最外层栈帧，从栈上取出 `argc` 和 `argv` 的地址，把 `%rsp` 对齐到 16 字节，然后把 `main` 的地址连同这些参数传给 `__libc_start_main`。后者才是真正的初始化函数：设置 `environ`、处理辅助向量、为静态链接的程序建立线程局部存储、设置栈保护用的金丝雀值、注册退出时的清理函数、运行构造函数，最后调用 `main` 并把返回值传给 `exit`。musl 的 `_start` 更短，汇编只负责把初始栈指针交给一个 C 函数 `_start_c`：

```c
void _start_c(long *p) {
    int argc = p[0];
    char **argv = (void *)(p + 1);
    __libc_start_main(main, argc, argv, _init, _fini, 0);
}
```

南大 PA 中 Navy 的 crt0 也是同样的结构：`start.S` 中的 `_start` 调用 `crt0.c` 中的 `call_main`，后者解析操作系统放在栈上的参数，调用 `main`，返回后调用 `exit`（具体代码见“进程”小节）。初始栈的精确布局由 System V ABI 规定，`execve` 怎样构造它见“进程”小节；动态链接的程序在 `_start` 之前还要先经过 `ld.so`，见“汇编、目标文件、链接与装载”小节。

程序的结束同样经过运行时环境。从 `main` 返回后，控制回到 `__libc_start_main`，它调用 `exit(ret)`。按 C 标准，`exit` 先以与注册相反的顺序调用所有 `atexit` 注册的函数（全局对象的析构函数也在这一步执行），然后冲刷并关闭所有打开的流，最后把控制权交还宿主环境，在 Linux 上就是 `exit_group` 系统调用。`_exit`/`_Exit` 则跳过前两步直接结束，所以在 `fork` 出的子进程里出错退出时应该用 `_exit`，以免把从父进程继承来的 stdio 缓冲区再冲刷一遍。`abort` 则向自己发送 `SIGABRT`，通常会留下 core dump。

### 全局对象的构造：.init_array

C++ 允许全局对象有构造函数：

```cpp
struct Logger {
    Logger()  { puts("ctor"); }
    ~Logger() { puts("dtor"); }
} g_logger;

int main() { puts("main"); }
```

在 Linux 上运行，输出依次是 ctor、main、dtor。这说明在 `main` 之前和之后都有代码在替我们调用函数。C 标准里没有构造函数，但 GCC 用扩展 `__attribute__((constructor))` 和 `__attribute__((destructor))` 也能达到同样的效果。

实现分三方协作。**编译器**为每个编译单元生成一个辅助函数，在其中依次构造本单元的全局对象（并用 `atexit` 一类的机制登记析构），再把这个辅助函数的地址写进一个名为 `.init_array` 的节。**链接器**把所有输入文件的 `.init_array` 节拼接在一起，于是得到一个 `void (*)(void)` 类型的函数指针数组，并用两个符号标出它的首尾。**运行时环境**在调用 `main` 之前遍历这个数组，逐个调用：

```c
extern void (*__init_array_start[])(void);
extern void (*__init_array_end[])(void);

static void run_init_array(void) {
    for (void (**f)(void) = __init_array_start; f < __init_array_end; f++)
        (*f)();
}
```

析构对应 `.fini_array`，在 `exit` 中按相反顺序执行。还有历史更早的 `.init`/`.fini` 两节，它们存放的是代码片段而不是指针数组：`crti.o` 提供函数的开头部分，`crtn.o` 提供结尾部分，中间夹着各目标文件贡献的片段，`crtbegin.o`/`crtend.o` 则由 GCC 提供，处理与编译器相关的部分。现代工具链主要使用 `.init_array`。可以用 `objdump -D -j .init_array` 或 `readelf -x .init_array` 看到这个数组里的地址，再用 `objdump -d` 找到它们指向的辅助函数。

这一机制有两个实际后果。第一，**自制运行时环境必须主动调用它**。南大 PA 里，带有全局对象的 C++ 测试程序在 Linux 上运行正常，但在 Nanos-lite 上运行时构造函数根本没有被调用，全局对象处于未初始化状态。原因是 Navy 默认的 crt0 没有遍历 `.init_array`；newlib 已经提供了做这件事的函数 `__libc_init_array`，只需在调用 `main` 之前补上这一调用。仙剑奇侠传的音乐解码库正好用到了这种全局对象。同理，裸机的链接脚本必须用 `KEEP(*(.init_array*))` 收集这些节并定义首尾符号，否则开启 `--gc-sections` 时它们会被当成没人引用的节丢掉。第二，**不同编译单元之间的构造顺序没有保证**，C++ 标准只规定同一编译单元内按定义顺序构造。一个全局对象的构造函数如果用到另一个文件里的全局对象，就可能读到未构造的对象，这就是所谓的“静态初始化顺序问题”（static initialization order fiasco），常见的解决方法是改用函数内的局部静态变量，在第一次使用时才构造。

反过来，构造函数也可以被拿来在 `main` 之前做 C 语言里做不到的事。AM 的 Linux native 实现需要在任何 AM 程序开始之前用 `mmap` 建好一段模拟的“物理内存”，C 中没有在 `main` 之前执行代码的标准方法，于是它用一个 C++ 全局对象的构造函数完成这项初始化。

### 软件模拟乘除法：libgcc

并不是所有的 C 运算都能翻译成单条指令。RISC-V 的基础整数指令集 RV32I（以及只有 16 个寄存器的 RV32E）没有乘除法，乘除法在 M 扩展里。一生一芯的 D 阶段让学生实现 RV32E 处理器，可测试程序里明明有 `a * b` 和 `a / b`，处理器为什么能正确运行？因为 GCC 发现目标 ISA 没有 M 扩展时，会把乘除运算编译成函数调用：

```c
int f(int a, int b) { return a * b + a / b; }
```

用 `-march=rv32e -mabi=ilp32e` 编译后反汇编，会看到 `call __mulsi3` 和 `call __divsi3`。这些函数在 GCC 的低层运行库 **libgcc** 中，用移位、加减和比较实现乘除，算法就是“信息表示与运算”节“位、字节与整数”小节讲过的移位相加乘法和移位相减除法。函数名里的 `si` 表示 32 位整数（single integer），`di` 表示 64 位（double integer）。常见的成员有：

| 函数 | 功能 | 何时出现 |
|---|---|---|
| `__mulsi3` / `__divsi3` / `__modsi3` | 32 位有符号乘、除、取余 | 没有 M 扩展的 32 位 RISC-V |
| `__udivsi3` / `__umodsi3` | 32 位无符号除、取余 | 同上 |
| `__muldi3` / `__divdi3` / `__udivdi3` / `__umoddi3` | 64 位乘除 | 在 32 位机器上用 `long long`、`uint64_t` |
| `__ashldi3` / `__lshrdi3` / `__ashrdi3` | 64 位移位 | 在没有 64 位移位指令的 32 位机器上 |
| `__addsf3` / `__muldf3` 等 | 单/双精度浮点运算 | 没有硬件浮点（软浮点 ABI） |

libgcc 通常在链接时自动加入，所以平时意识不到它的存在。但它属于“默认库”，一旦用了 `-nostdlib` 或 `-nodefaultlibs`，就会出现 `undefined reference to '__udivdi3'` 之类的链接错误。解决办法有三种：显式加上 `-lgcc`；把 libgcc 中需要的几个函数移植进自己的运行时库（一生一芯 AM 的 `riscv32e-npc` 就是这样做的）；或者确认 `-march` 选项与预编译库的变体匹配（multilib 的问题见“汇编、目标文件、链接与装载”小节）。在 32 位平台上移植操作系统时，常见的报错是 `__umoddi3` 未定义，起因往往只是内核某处对 64 位时间戳做了一次取模。

浮点运算的情况更极端。南大 PA 的整个体系（NEMU、AM、Nanos-lite、Navy）都不支持浮点：NEMU 没有浮点部件，在 AM 中执行浮点运算是未定义行为，操作系统不把浮点寄存器算作上下文的一部分，newlib 也以“无浮点”的配置编译。需要实数的程序改用定点数库（见“信息表示与运算”节的“定点、浮点与低精度格式”小节）。这也是在做运行时环境的设计取舍：凡是运行时环境不提供的能力，要么由编译器用软件模拟，要么就规定为不可用。

### 运行时环境的兼容层

既然“运行时环境 = 一组 API 的实现”，那么同一组 API 就可以在完全不同的底层上实现，让为某个环境编写的程序在另一个环境上运行。这就是兼容层（compatibility layer），它把移植问题变成了实现一组接口的问题。南大 PA 里有一连串这样的例子：

- **AM 的 native 实现**：用 Linux 进程实现 AM 的 API。`putch` 用 `putchar` 实现，`halt` 用 `exit` 实现，堆区用 POSIX 共享内存加 `mmap` 模拟出一段“物理内存”，输入输出用 SDL 库实现，上下文切换用 `ucontext` 实现。好处是 AM 程序可以先在 native 上跑通再放到模拟器或自制处理器上，从而把软件 bug 和硬件 bug 区分开。
- **Navy 的 native 模式**：Navy 是 PA 中运行在自制操作系统之上的应用程序集合，它的运行时环境由系统调用封装库 libos、newlib 和几个特殊的设备文件组成。在 native 模式下，应用程序绕开 libos 和 newlib，直接链接 Linux 的 glibc，并用不到 300 行代码模拟出 `/dev/events`、`/dev/fb` 等特殊文件，借助 `LD_PRELOAD` 把程序中写死的路径重定向到宿主机的目录。这样，除 libos 和 newlib 之外的所有 Navy 代码都能在 Linux 上直接调试。
- **反方向的 libam**：Navy 中有一个库 libam，它用 Navy 的运行时环境实现 AM 的 API。于是原本跑在裸机上的 AM 程序（打字游戏、基准测试程序、红白机模拟器）又能作为用户程序跑在自制操作系统上。

把这一思路推广到真实系统上，就是 Wine 和 WSL。Wine 用 Linux 的运行时环境实现 Windows 的 API（Win32 库函数、可执行文件加载），让 Windows 程序直接在 Linux 上运行。它不模拟 CPU，所以不是模拟器，名字本身就是“Wine Is Not an Emulator”的缩写。WSL 的第一代走相反方向，在 Windows 内核中加入专门的支持，把 Linux 系统调用翻译成 Windows 内核的操作。但真实的运行时环境接口极其庞大，越依赖冷僻接口的程序越难兼容，所以 WSL2 放弃了“兼容运行时环境”这条路，改为在轻量级虚拟机里运行一个真正的 Linux 内核（虚拟化见“操作系统”节的“虚拟化与容器”小节）。对照之下，Navy 的运行时环境足够小，它的兼容层只要几百行代码，这些技术背后的原理在这个小规模的例子里就能看清楚。

这一主题的线索最终汇成一张层次图：硬件实现 ISA，AM 把 ISA 的差异包装成统一的 API，klib 或 libc 在 API 之上提供方便的库函数，操作系统又在此基础上为每个进程提供一个隔离的运行时环境。每一层都是下一层的“用户”、上一层的“运行时环境”，只要接口不变，任何一层都可以被替换，这就是兼容层可行的原因。

## 参考来源

本小节参考了以下公开课程与教材的相关讲义、笔记与实验文档。所有正文均为原创重写，未逐句引用任何来源。

- 南京大学 ICS PA（一生一芯配套实验）讲义：2026 版 2.3“程序，运行时环境与 AM”（最简运行时环境、`n*m` 到 `n+m`、AM 的五个模块、TRM 的 API、AM 程序的构建与启动流程、klib、计算机系统中的约定与未定义行为、UB 与 datalab、`sprintf` 与 `stdarg`、计算机是个抽象层）、2.5（`putch` 归入 TRM 的理由、基于 `putch` 的 `printf`、klib 中只分配不释放的 `malloc`）、3.3（Navy 与 newlib、crt0 与 `call_main`、`_sbrk` 与 `printf` 的缓冲区申请、缓冲区与系统调用开销）、3.5（Project-N 不支持浮点、Navy 的 native 模式、Wine/WSL 与运行时环境兼容、libam、C++ 全局对象与 `.init_array`、`__libc_init_array`）；2016 版 4.2（用 `setjmp`/`longjmp` 从 `raise_intr` 跳回 `cpu_exec`）；jyy 2020 版第 6 讲（整数溢出与未定义行为）与 Lab2“x86-64 内联汇编”（`asm_setjmp`/`asm_longjmp`）；Nexus-AM native 实现说明。
- 中国科学院大学“一生一芯”：v26.07 讲义 D1“C 语言标准与应用程序二进制接口”（运行时环境与 `crt*.o`、C 标准的实现、程序执行语义、四类不确定行为）、D8“支持 RV32E 的 NPC”（libgcc 软件乘除法）、F4（C 程序的状态机模型）；2407 期讲义幻灯片 9（独立环境运行时、QEMU `virt` 上的最小程序）、幻灯片 17“程序的机器级表示（上）”（溢出、移位、除零的 ISA 语义与 sanitizer）；2607 期幻灯片 10（宿主环境与独立环境、用解释器执行 C 语句）；2306 期幻灯片 11（AM 的模块划分）。
- 南京大学《操作系统：设计与实现》（蒋炎岩）：2026 春第 2 讲（操作系统上的最小程序）、第 9 讲与第 10 讲“C 标准库和实现”（libc 的分类、独立环境头文件、`setjmp`/`longjmp` 的栈帧语义、`FILE` 与 `printf` 家族、`err`/`perror`、`environ`、crt1.o 与 `__libc_start_main`、调试 musl、用 `setjmp` 反推调用约定）；AbstractMachine 规范；2021 春实验 L0（klib、i386 可变参数技巧的移植性问题、freestanding 头文件）；2024 春实验 M2（基于 `setjmp`/`longjmp` 的协程与 `_FORTIFY_SOURCE`）。
- CMU 15-213《Introduction to Computer Systems》：2026 秋 Lecture 18 "System-Level I/O"（标准 I/O 流与缓冲、`strace` 观察、I/O 函数的选择、RIO 包）及 Recitation 11；2015 秋 Lecture 15 "Exceptional Control Flow: Signals and Nonlocal Jumps"（`setjmp`/`longjmp` 的语义、实现与限制，`sigsetjmp`/`siglongjmp`）；2019 春 18-613 Lecture 3 "C and Data Structures"。
- UC Berkeley CS162《Operating Systems and Systems Programming》：2026 秋 Lecture 4、Lecture 5（流接口、`fread` 与 `read` 的对比、缓冲对可见性的影响）。
- UC Berkeley CS61C《Great Ideas in Computer Architecture》：2026 秋 Lecture 3 "C Basics" 与课程笔记 "C Variables"（未初始化变量与未定义行为）。
- Stanford CS110《Principles of Computer Systems》：2019 冬、2020 冬、2021 冬讲义（文件描述符与 `FILE*`、iostream 的比较）。
- PULP 平台培训材料：PULPissimo 深入讲解（PULP-SDK 与 pulp-runtime、crt0 到 `main` 的最小初始化、链接脚本）。
