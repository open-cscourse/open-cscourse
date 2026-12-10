# C 语言基础

## 本小节要回答的问题

- 会写 Python / Java 的人，要写出正确的系统级 C 程序，最少要掌握什么？
- 三层
    - 语言轮廓：标准、类型、控制流、`static` / `const` / `volatile`
    - 核心：指针，以及建立在指针上的数组和字符串
    - 组织数据：结构体、联合体、函数指针、`void *` 泛型、链表

## 本小节的范围

- 类型宽度、有/无符号转换、字节序、结构体对齐：见“位、字节与整数”
- 数组、结构体、函数调用的汇编形态：见“程序的机器级表示”
- 预处理与宏：见“编译过程与编译前端”
- `static` / `extern` 在目标文件里：见“汇编、目标文件、链接与装载”
- `malloc` / `free` 与内存错误：见“内存管理与堆分配器”
- 未定义行为、标准 I/O：见“C 语义、标准库与运行时环境”

## C 语言概览与基本类型

## C 的定位：可移植的“高级汇编”

- 1972 年前后 Ritchie 在贝尔实验室设计，为了重写 Unix
    - 操作系统第一次不用汇编写 → 移植只需移植编译器
- 贴近机器：变量 = 地址 + 长度，连续的 C 代码 ≈ 连续的机器指令
- 小：没有类、异常、垃圾回收，功能放在库里
- 信任程序员：不检查越界、不初始化变量、指针随意转换
- 编译成本机代码：快，但与平台绑定，改了要重编

## 与其他语言对比

| | C | Java | Python | Rust |
|---|---|---|---|---|
| 基本单位 | 函数 | 类 | 模块 | 函数、trait |
| 执行 | 本机码 | 字节码 + JVM | 解释 | 本机码 |
| 内存管理 | 手工 | GC | 引用计数 + GC | 所有权 |
| 越界 | 不检查 | 异常 | 异常 | 检查 |
| 整数宽度 | 依平台 | 固定 | 任意精度 | 固定 |

- 新系统程序：Rust、Go 往往更好；但内核、解释器、固件、libc 仍是 C

## 标准的演进

| 版本 | 年份 | 要点 |
|---|---|---|
| K&R | 1978 | 事实标准 |
| C89/90 | 1989 | 函数原型、`const`、`volatile`、`void *` |
| C99 | 1999 | `//`、混排声明、`long long`、`_Bool`、`stdint.h`、变长数组、指定初始化器、柔性数组 |
| C11 | 2011 | 线程与原子、`_Generic`、`_Static_assert`、删除 `gets` |
| C17 | 2018 | 只修缺陷 |
| C23 | 2024 | `bool` 关键字、`nullptr`、`typeof`、`constexpr`、强制补码 |

- `gcc -std=c17`；`-std=gnu17` = 标准 + GNU 扩展；打印 `__STDC_VERSION__` 查看

## 第一个程序

```c
#include <stdio.h>

int main(void) {
    printf("Hello, %s!\n", "world");
    return 0;              /* 进程退出状态，0 = 成功 */
}
```

- `gcc -Wall -Wextra -std=c17 -g -o hello hello.c`
- 警告一直开着：C 编译器能查的本来就不多
- **先声明后使用**：函数原型放 `.h`，定义放 `.c`

## 整数类型：标准只规定下限

| 类型 | 最小宽度 | 64 位 Linux |
|---|---|---|
| `char` | 8 位 | 1 字节 |
| `short` | 16 位 | 2 字节 |
| `int` | **16 位** | 4 字节 |
| `long` | 32 位 | 8 字节（Windows 上是 4） |
| `long long` | 64 位 | 8 字节 |

- 只保证 `long long` ≥ `long` ≥ `int` ≥ `short` ≥ `char`
- 具体宽度由 ABI 决定，见“位、字节与整数”

## 定宽整数与 sizeof

| 类型 | 用途 |
|---|---|
| `int32_t`、`uint8_t` … | 恰好 N 位：协议、文件格式、寄存器 |
| `intptr_t`、`uintptr_t` | 装得下指针的整数 |
| `size_t`（无符号） | 对象大小、下标，`%zu` |
| `ptrdiff_t`（有符号） | 指针之差 |

- `sizeof` 是**编译期**运算符：`sizeof(i++)` 不会让 `i` 加一
- `sizeof(char)` 恒为 1

## 基本类型的几个坑

- `char` 有无符号由实现决定：x86 有符号，ARM/RISC-V Linux 无符号
    - 处理字节用 `unsigned char`；`getchar()` 返回 `int` 是为了容纳 `EOF`
- 字符常量是 `int`：`sizeof('a') == 4`（C++ 里是 1）
- `char`、`short` 运算时先提升为 `int`：`200 + 100` 得 300
- 浮点转整数向零截断：`(int)-2.7 == -2`；超出范围是未定义行为

## 真与假

- 0、空指针、0.0 为假，其他一律为真
- 关系、逻辑运算的结果是 `int` 的 0 或 1
- C99 `_Bool` + `<stdbool.h>`；C23 起 `bool` / `true` / `false` 是关键字
    - `(bool)0.5` 为真，`(int)0.5` 为 0
- 地道写法：`if (p)`、`while (n--)`、`if (x & MASK)`
- 陷阱：`if (x = 0)` 是赋值，永远不进分支
    - `-Wall` 会警告；有意为之时写 `if ((c = getchar()) != EOF)`

## 局部变量不会自动初始化

```c
int x = 0;
int y;            /* 未初始化：栈上的残留值 */
x++;
y += x;           /* 读未初始化的值：未定义行为 */
printf("x=%d, y=%d\n", x, y);   /* y 可能是 1，也可能是 22622 */
```

- 改一行无关代码，输出就可能变：“海森堡 bug”
    - 对比：每次都能复现的“玻尔 bug”
- 对策：**声明时就初始化**
- 全局变量、`static` 变量保证初始为 0

## 运算符优先级：记住三条

- 后缀最紧：`*p++` 是 `*(p++)`，`*a[3]` 是 `*(a[3])`
- 按位运算**低于**比较
    - `x & 1 == 0` 是 `x & (1 == 0)`，恒为假
    - 要写 `(x & 1) == 0`
- 移位低于加减：`1 << n - 1` 是 `1 << (n - 1)`
- 整数除法向零取整：`-7 / 2 == -3`，`-7 % 2 == -1`
- 拿不准就加括号

## 控制流：省略花括号

```c
if (x != 0)
    printf("x 不为 0\n");
    printf("这一行无论如何都会执行\n");
```

- 无花括号时只有**一条**语句属于分支，缩进不算数
- 真实事故：2014 年苹果 TLS 的“goto fail”（CVE-2014-1266）
    - 一行 `goto fail;` 被复制成两行，第二行无条件执行
    - 服务器密钥交换消息的签名校验被整体跳过
- 规矩：控制结构的主体一律加花括号

## 控制流：switch 与循环

```c
switch (op) {
case '+': r = a + b; break;
case 'q':                   /* 有意贯穿 */
case 'Q': done = true; break;
default:  fprintf(stderr, "未知运算\n"); break;
}
```

- 忘写 `break` 会一路贯穿；`-Wimplicit-fallthrough`、C23 `[[fallthrough]]`
- `case` 标签必须是整数常量表达式
- `for` 可能一次不执行；`do-while` 至少一次，结尾分号别漏

## goto 的正当用途：出错清理

```c
int process(const char *path) {
    int ret = -1;
    FILE *f = fopen(path, "r");
    if (!f) goto out;
    char *buf = malloc(4096);
    if (!buf) goto close_file;
    if (parse(f, buf) < 0) goto free_buf;
    ret = 0;
free_buf:   free(buf);
close_file: fclose(f);
out:        return ret;
}
```

- C 没有异常和析构，资源按逆序释放；Linux 内核里随处可见

## 函数与头文件

- 参数**只按值传递**（下一主题展开）
- C23 之前 `int f();` = 参数未说明，无参数要写 `int f(void)`
- 头文件 = 合同：只放声明、类型、宏；源文件要包含自己的头文件
- 包含保护与宏的陷阱：见“编译过程与编译前端”

## 头文件不一致的后果

```c
typedef struct helper_args {
#ifdef ABC
    char *aux;
#endif
    char *string;
    char target;
} helper_args_t;
```

- `app.c` 用 `-DABC`、`lib.c` 不用 → 两边成员偏移不同
    - 各自编译通过，链接器只按名字连接，不查类型
    - `lib.c` 读到的 `string` 其实是未初始化的 `aux`：未定义行为
- 同一类型在所有编译单元里必须定义一致，宏在 Makefile 统一设置

## 三个独立的属性

- **作用域**：名字在源代码哪里可见（块 / 文件）
- **存储期**：对象活多久
    - 自动（栈帧）、静态（`.data`/`.bss`）、分配（`malloc`）、线程
- **链接**：不同文件里同名是否同一实体
    - 外部、内部、无

## 常见声明的三项属性

| 写法 | 位置 | 作用域 | 存储期 | 链接 |
|---|---|---|---|---|
| `int x;` | 函数内 | 块 | 自动 | 无 |
| `static int x;` | 函数内 | 块 | **静态** | 无 |
| `int x;` | 函数外 | 文件 | 静态 | 外部 |
| `static int x;` | 函数外 | 文件 | 静态 | **内部** |
| `extern int x;` | 任意 | 依位置 | 静态 | 外部 |
| `static int f(void)` | 函数外 | 文件 | — | **内部** |

## static 的两种含义

```c
int next_id(void) {
    static int counter = 0;   /* 只初始化一次 */
    return ++counter;         /* 1, 2, 3, ... */
}
```

- 函数内：改变**存储期**，值在调用之间保留
    - 代价：不可重入（`strtok` → `strtok_r`）
- 函数外：改变**链接**，只在本文件可见 = “文件私有”
    - 不导出的函数、全局变量一律加 `static`
- `extern int verbose;` 放头文件，定义放某一个 `.c`
- `register` 已过时；`auto` 在 C23 里改为类型推导

## 常量的三种写法

| | `const` 变量 | `#define` | `enum` |
|---|---|---|---|
| 生效时机 | 编译期检查 | 编译前文本替换 | 编译期 |
| 类型 | 有 | 无 | `int` |
| 作用域 | 有 | 无视作用域 | 有 |
| 作数组长度、`case` | **不能** | 能 | 能 |
| 调试器可见 | 能 | 通常不能 | 能 |

- C 的 `const int n` 不是常量表达式（与 C++ 不同）
- `int size = 10; int a[size];` 是变长数组；用 `enum { SIZE = 10 };`

## const 与指针

| 声明 | 改 `*p` | 改 `p` |
|---|---|---|
| `const int *p` | 否 | 能 |
| `int *const p` | 能 | 否 |
| `const int *const p` | 否 | 否 |

- 从变量名往左读：`int *const p` = “p 是 const 指针，指向 int”
- 用途是表达接口约定：`size_t strlen(const char *s)`
- 去掉 `const` 再改一个 `const` 对象：未定义行为
- 全局 `const` 在 `.rodata`；局部 `const` 仍在栈上

## volatile：别替我优化这次访存

- 编译器假设：内存只会被本程序的代码改变
    - 于是缓存到寄存器、删掉被覆盖的写、把读提到循环外
- 不成立的场合
    - 内存映射的设备寄存器
    - 信号处理程序修改的变量
    - 被 `setjmp`/`longjmp` 跨越的局部变量
- `volatile`：每一次读写都是可观察行为，次数和顺序不能变

## volatile 实验（南大 PA）

```c
void fun(void) {
    extern unsigned char _end;
    volatile unsigned char *p = &_end;  /* 设想是设备寄存器 */
    *p = 0;
    while (*p != 0xff) ;   /* 等设备置 0xff */
    *p = 0x33;
    *p = 0x34;
    *p = 0x86;             /* 向设备发三条命令 */
}
```

- 有 `volatile`：`-O2` 下每次读写都保留

## 去掉 volatile 之后（gcc -O2，x86-64）

```
fun:
    movb $0, _end(%rip)    # 写 0
.L2:
    jmp  .L2               # 死循环，不再读内存
```

- 编译器推理：刚写了 0，没人会改 → 条件恒真
- 后面三次写永远执行不到 → 删除
- 即使循环能退出，三次写也会合并成一次
- 只读状态寄存器：`const volatile uint32_t *status`
- 设备访问：见“互连与输入输出”章

## volatile 不能做什么

- **不保证原子性**：`volatile int c; c++;` 仍是读—加—写三步
- **不保证线程间的顺序**
    - 不约束其他非 `volatile` 访存的重排
    - 不产生处理器的内存屏障指令
- 多线程同步：用 C11 `<stdatomic.h>` 或锁
    - 见“并发与并行编程”章的“语言内存模型与原子操作”
- 把 `volatile` 当线程同步工具：流传很广的误用

## 命令行参数

```c
int main(int argc, char *argv[]) {
    printf("收到 %d 个参数\n", argc);
    for (int i = 0; i < argc; i++)
        printf("argv[%d] = %s\n", i, argv[i]);
    return 0;
}
```

- `./args 61C "rocks hard" *.h` → `argc == 5`（设有 `a.h`、`b.h`）
    - `./args`、`61C`、`rocks hard`、`a.h`、`b.h`
- `argv[0]` 是程序名，`argv[argc] == NULL`
- 引号、通配符由 shell 处理；数值用 `strtol` 转（`atoi` 不报错）

## 用 getopt 解析选项

```c
#include <unistd.h>
int opt, verbose = 0, sets = 0;
const char *trace = NULL;
while ((opt = getopt(argc, argv, "hvs:t:")) != -1) {
    switch (opt) {
    case 'v': verbose = 1; break;
    case 's': sets = atoi(optarg); break;
    case 't': trace = optarg; break;
    case 'h': usage(argv[0]); return 0;
    default:  return 1;          /* 返回 '?'：未知选项或缺参数 */
    }
}
for (int i = optind; i < argc; i++) /* 剩下的普通参数 */ ;
```

## getopt 要点

- 选项串 `"hvs:t:"`：字母后加冒号 = 必须带参数
    - `-s 4` 与 `-s4` 等价，`optarg` 指向 `"4"`
- 解析完返回 $-1$；`optind` = 下一个待处理的下标
- 长选项 `--verbose`：GNU `getopt_long`
- CMU Cache Lab 的模拟器正是这样接收 `-s`、`-E`、`-b`、`-t`
- 退出状态：0 成功，非 0 失败（`EXIT_SUCCESS` / `EXIT_FAILURE`）
    - shell 和 `make` 靠它判断成败

## 指针、数组与字符串

## 内存是一个巨大的字节数组

| 地址 | `0x100`–`0x103` | `0x104`–`0x107` | `0x108`–`0x10F` |
|---|---|---|---|
| 内容 | `3` | `'b' 'y' 'e' '\0'` | `0x100` |
| 是什么 | `int x` | `char s[4]` | `int *p` |

- 每个字节有一个地址；变量的地址 = 首字节的地址
- 数据 = **地址 + 类型**，类型是对一段内存的解读方式
- **指针是存放地址的变量**

## 声明、取地址、解引用

```c
int x = 3;
int *p;          /* 声明：*p 是一个 int */
p = &x;          /* &：取 x 的地址 */
printf("%d\n", *p);   /* *：读 p 所指的 int → 3 */
*p = 5;          /* 写 p 所指的 int → x == 5 */
```

- `*` 在声明里表示“是指针”，在表达式里表示“那个对象”
- 陷阱：`int *p, q;` 中 `q` 是 `int`
- 指针大小 = 地址宽度（64 位上都是 8 字节）
- 打印用 `%p` 和 `(void *)p`；用 `%x` 是错的

## 指针类型决定怎样解读

- `int *` 读 4 字节当整数，`char *` 读 1 字节，`double *` 读 8 字节
- 转成 `unsigned char *` 逐字节读 → 看到字节序
- 用 `float *` 读 `int` 对象：违反严格别名规则，未定义行为
    - 换类型解读：用 `memcpy` 或联合体
- 别名：两个指针指向同一对象
    - `*a += *b; *a += *b;` 编译器不能只读一次 `*b`
    - C99 `restrict`：向编译器承诺没有别名

## 空指针、野指针、悬空指针

```c
void f(void) {
    int *ptr;      /* 只分配了指针本身 */
    *ptr = 5;      /* 往随机地址写 */
}
```

- 空指针 `NULL`（C23 `nullptr`）：表示“没有”，解引用通常立刻段错误
- 野指针：未初始化，可能悄悄改掉别的变量，很久后才出错
- 悬空指针：对象已不在（返回局部变量地址、`free` 后再用）
    - 见“内存管理与堆分配器”
- 规矩：声明时就初始化，暂时没有对象就置 `NULL`

## C 只有按值传递

```c
void add_one(int x)  { x = x + 1; }    /* 改的是副本 */
void add_one_p(int *p) { *p = *p + 1; }

int y = 3;
add_one(y);       /* y 仍是 3 */
add_one_p(&y);    /* y 变成 4 */
```

- 传进去的是地址的**副本**，但它与原地址指向同一对象
- “用指针模拟按引用传递”

## swap 与传指针的三个理由

```c
void swap(int *a, int *b) {
    int tmp = *a;
    *a = *b;
    *b = tmp;
}
int x = 42, y = 54;
swap(&x, &y);      /* x == 54, y == 42 */
```

1. 修改调用者的变量
2. 返回多个结果：`int divide(int a, int b, int *rem)`
    - `scanf("%d", &n)` 忘了 `&`：把 `n` 的值当地址写
3. 避免复制大结构体：`const struct config *cfg`

## 指向指针的指针

```c
void advance_wrong(int *p) { p = p + 1; }    /* 改副本 */
void advance(int **h)      { *h = *h + 1; }  /* 改调用者的指针 */

int arr[3] = {50, 60, 70};
int *q = arr;
advance_wrong(q);   /* q 仍指向 50 */
advance(&q);        /* q 指向 60 */
```

- 要改的对象是 `int *`，参数就是 `int **`（句柄）
- 常见：链表头插、`strtol` 的 `char **endptr`、`argv`

## 数组

```c
int a[5];                          /* 局部：内容是垃圾 */
int b[5] = {1, 2};                 /* {1, 2, 0, 0, 0} */
int c[] = {795, 635};              /* 长度 2 */
int d[100] = {[3] = 7, [99] = 1};  /* 指定初始化器 */
size_t n = sizeof c / sizeof c[0]; /* 2，只对真数组有效 */
```

- 不记录长度，不检查下标
- 下标就是指针运算：$a[i] \equiv *(a + i)$

## 指针运算按元素计

| `A` 的类型（`A == 0x100`） | `A + 1` | `A + 3` |
|---|---|---|
| `char *` | `0x101` | `0x103` |
| `int *` | `0x104` | `0x10C` |
| `double *` / `int **` | `0x108` | `0x118` |

- 合法：指针 ± 整数；同一数组内两指针相减（`ptrdiff_t`）、比较
- 可以指向末元素**之后**一个位置，但不能解引用
- 按字节算地址：先转 `char *`，写 `(char *)p + nbytes`

## 自增与解引用

| 表达式 | 等价 | 效果 |
|---|---|---|
| `*p++` | `*(p++)` | 取当前元素，指针后移 |
| `(*p)++` | | 当前元素加一 |
| `*++p` | `*(++p)` | 指针先后移再取 |
| `++*p` | `++(*p)` | 元素先加一再取 |

- 逐字节复制字符串：`while ((*dst++ = *src++) != '\0') ;`

## 数组不是指针

| | `int a[3];` | `int *p = a;` |
|---|---|---|
| 是什么 | 12 字节的数组本身 | 8 字节变量，存一个地址 |
| `sizeof` | 12 | 8 |
| `&` | 值同 `a`，类型 `int (*)[3]` | 指针自己的地址 |
| 赋值、自增 | 编译错误 | 可以 |

- `a`、`&a`、`&a[0]` 打印出同一个地址：内存里没有存“数组地址”的变量
- **退化**：除 `sizeof`、`&`、字符串初始化外，数组表达式都变成首元素指针

## 数组参数会退化

```c
void print_len(int arr[10]) {     /* 实际是 int *arr */
    printf("%zu\n", sizeof arr);  /* 8，不是 40！ */
}
```

- `[10]` 被忽略；gcc：`-Wsizeof-array-argument`
- **传数组必须同时传长度**：`void sum(const int *a, size_t n)`
    - `memcpy`、`qsort`、`fgets` 都这样
- 字符串例外：靠 `'\0'` 标记结尾
- `char *argv[]` 与 `char **argv` 等价

## 越界与多维数组

```c
int a[10];
for (int i = 0; i <= 10; i++)   /* 差一错误：写了 a[10] */
    a[i] = 0;
```

- 不检查：改掉邻居、返回地址，或者“什么都没发生”
    - 工具：`-fsanitize=address`、Valgrind
- `int m[3][4]` 行优先连续；传参要写明列数
    - `void f(int rows, int m[][4]);` 或 C99 `int m[rows][cols]`
- 指针数组 `int **`：各行独立、可不等长、多一次访存

## C 字符串

| `H` | `e` | `l` | `l` | `o` | `!` | `\0` |
|---|---|---|---|---|---|---|
| 48 | 65 | 6c | 6c | 6f | 21 | 00 |

- 以 `'\0'` 结尾的 `char` 数组；长度不含 `'\0'`，存储要多 1 字节
- `strlen` 是 $O(n)$：`for (i = 0; i < strlen(s); i++)` 总共 $O(n^2)$
- 长度按**字节**：`strlen("中文") == 6`（UTF-8）
- `'a'` 是整数 97，`"a"` 是 2 字节数组

## 字面量与字符数组

```c
char *a = "162 is the best";   /* 指向只读字面量 */
char b[] = "162 is the best";  /* 16 字节数组，内容是副本 */
```

| | `a` | `b` |
|---|---|---|
| `sizeof` | 8 | 16 |
| 存放 | 指针在栈上，字符在 `.rodata` | 整个数组在栈上 |
| 修改 `[0]` | 未定义行为，通常段错误 | 可以 |

- 字面量类型是 `char[N]`（历史原因），应写 `const char *a`

## 字符串函数的陷阱

| 函数 | 陷阱 |
|---|---|
| `strcmp` | 返回负/0/正；**不能用 `==` 比较内容** |
| `strcpy`、`strcat` | 目标不够大就溢出 |
| `strncpy` | 源长 ≥ n 时**不补** `'\0'` |
| `strncat` | 总会补 `'\0'`，目标需 `strlen(d)+n+1` |
| `snprintf` | 截断并补 `'\0'`，返回本来要写的长度 |
| `strtok` | 改写原串，有静态状态，用 `strtok_r` |

- 调用者负责保证缓冲区够大，库函数不检查

## 差一字节与格式串

```c
char *copy_string(const char *in) {
    char *out = malloc(strlen(in));   /* 错：应为 strlen(in) + 1 */
    strcpy(out, in);                  /* 越界写 1 字节 */
    return out;
}
```

- 平时往往不出事 → 靠 Valgrind / ASan 发现
- `printf(buf)`：格式化字符串漏洞，写 `printf("%s", buf)`
- `scanf("%s", buf)`、`gets`（C11 已删除）：不限长度
    - 至少写 `scanf("%15s", buf)`，更好用 `fgets`
- `isdigit((unsigned char)c)`：负的 `char` 传给 `<ctype.h>` 是未定义行为

## 例：原地反转字符串

```c
void reverse(char *s) {
    char *l = s;
    char *r = s + strlen(s);   /* 指向 '\0' */
    while (l < r) {            /* 同一数组内可比较 */
        r--;
        if (l == r) break;
        char t = *l;
        *l++ = *r;
        *r = t;
    }
}
```

- `reverse("abc")` 会改只读内存；先放进 `char buf[] = "abc";`

## 结构体、函数指针与数据结构

## 结构体

```c
struct point { int x; int y; };

struct point p1 = {1, 2};
struct point p2 = {.y = 5, .x = 3};   /* 指定初始化器 */
struct point *ptr = &p1;
ptr->x = 10;           /* 等价于 (*ptr).x = 10 */
/* *ptr.x 是 *(ptr.x)：编译错误 */

typedef struct { uint16_t secs; uint16_t year; } song_t;
```

- 标签有自己的命名空间：类型名是 `struct point`
- `typedef` 只起别名；Linux 内核风格偏爱直接写 `struct`

## 结构体不是对象

- 可以整体赋值、按值传参、按值返回：都复制全部字节
    - 连里面的数组也一起复制 → 大结构体传指针
- 不能用 `==` 比较；`memcmp` 也不可靠（填充字节内容不定）
- 没有方法、构造、析构、访问控制，`.` 只是按偏移访问
- 惯用法：`void point_move(struct point *p, int dx, int dy)`
    - 第一个参数扮演 `this` / `self`
- 布局与对齐：见“位、字节与整数”

## 嵌套与自引用

```c
struct inner { int i; char c; };
struct outer { char tag[10]; struct inner in; };
struct outer o, *op = &o;
o.in.i = 42;
op->in.c = 'b';

struct node {
    int value;
    struct node *next;   /* 不能含自己，但能含指向自己的指针 */
};
```

- 自引用结构体是链表、树的基础

## 位域

```c
struct ieee754d {          /* gcc、小端：先声明的字段占低位 */
    uint64_t frac : 52;
    uint64_t exp  : 11;
    uint64_t sign : 1;
};
double x = -6.25;
struct ieee754d d;
memcpy(&d, &x, sizeof d);  /* sign=1, exp=1025, frac=0x9000000000000 */
```

- 位的分配顺序、能否跨单元、允许的类型：都由实现决定
- 宽度不能超过声明类型；不能取地址
- 可移植写法：移位加掩码 `(bits >> 52) & 0x7FF`

## 联合体

- 所有成员偏移都是 0，共享同一块内存
- 大小 = 最大成员按对齐取整：`union { int i; short s[3]; }` 是 8
- 只有最后写入的成员有意义
- 三类用途
    - 同一段字节多种解读（C 允许，C++ 不允许）
    - 带标签的联合体 = 和类型
    - 节省空间：堆分配器的空闲块存链表指针
- C11 匿名联合体：直接写 `v->i`

## 带标签的联合体

```c
struct value {
    enum { V_INT, V_DOUBLE, V_STRING } kind;
    union { long i; double d; char *s; } as;
};
void print_value(const struct value *v) {
    switch (v->kind) {
    case V_INT:    printf("%ld\n", v->as.i); break;
    case V_DOUBLE: printf("%g\n",  v->as.d); break;
    case V_STRING: printf("%s\n",  v->as.s); break;
    }
}
```

- 解释器表示动态类型值的标准做法
- 标签与内容一致要自己维护，C 不检查

## 柔性数组成员

```c
struct block {
    size_t size;
    unsigned char payload[];   /* 必须是最后一个成员 */
};
struct block *b = malloc(sizeof(struct block) + n);
b->size = n;
```

- `sizeof` 不含 `payload`，分配时加上数据长度
- 前身：GNU 零长度数组 `payload[0]`
    - CMU malloc 实验用它加匿名联合体声明堆块
- 新代码用标准的柔性数组成员

## 函数指针

```c
int square(int x) { return x * x; }

int (*fp)(int);   /* 指针，指向“int → int”的函数 */
fp = square;      /* 等价于 &square */
int r = fp(5);    /* 等价于 (*fp)(5)，r == 25 */
```

- 括号不能省：`int *fp(int);` 是返回 `int *` 的**函数**
- 机器级：一条间接调用指令

## 高阶函数

```c
void map_inplace(int *arr, size_t n, int (*f)(int)) {
    for (size_t i = 0; i < n; i++)
        arr[i] = f(arr[i]);
}
int times2(int x)  { return 2 * x; }
int times10(int x) { return 10 * x; }

int a[] = {3, 1, 4};
map_inplace(a, 3, times2);    /* {6, 2, 8} */
map_inplace(a, 3, times10);   /* {60, 20, 80} */
```

## 函数指针的用途

- 回调：`qsort` / `bsearch` 的比较函数、`atexit`、`signal`、`pthread_create`
- 分派表：按操作码或命令名查表调用

```c
struct command { const char *name; int (*handler)(char *args); };
static const struct command commands[] = {
    { "help", cmd_help }, { "c", cmd_continue }, { "q", cmd_quit },
};
```

- 用 C 实现多态：结构体里放一组函数指针
    - Linux `struct file_operations`：每个驱动填自己的 `read`、`write`
- `typedef int (*cmp_fn)(const void *, const void *);`

## 读复杂声明

- 后缀 `()` `[]` 比前缀 `*` 结合得紧
- 从名字出发：先向右读，碰到 `)` 再向左读，跳出括号后重复

| 声明 | 读法 |
|---|---|
| `int *p[13]` | 13 个元素的数组，元素是 `int *` |
| `int (*p)[13]` | 指针，指向 13 个 `int` 的数组 |
| `int *f(void)` | 函数，返回 `int *` |
| `int (*f)(void)` | 指针，指向返回 `int` 的函数 |
| `int (*fs[4])(int)` | 4 个函数指针的数组 |

## 用 sizeof 自测（64 位）

| 声明 | `sizeof x` | `sizeof *x` | `sizeof **x` |
|---|---|---|---|
| `int x[3]` | 12 | 4 | 不合法 |
| `int *x[3]` | 24 | 8 | 4 |
| `int (*x)[3]` | 8 | 12 | 4 |
| `int (*x[3])` | 24 | 8 | 4 |

- 多余的括号不改变含义：`int (*x[3])` 就是 `int *x[3]`
- 第三行只分配了 8 字节的指针，所指数组还不存在

## signal：用 typedef 拆开

```c
void (*signal(int sig, void (*func)(int)))(int);
```

- signal 是函数，参数是 `int` 和一个函数指针，返回一个函数指针

```c
typedef void (*sighandler_t)(int);
sighandler_t signal(int sig, sighandler_t func);
```

- 原则：不写需要“解谜”的声明，中间类型用 `typedef` 命名
- 读别人的声明：`cdecl` 工具

## void 指针

- 任何对象指针 ↔ `void *` 隐式转换，不必强转
    - 所以 `int *p = malloc(n * sizeof *p);` 不需要 `(int *)`
- **不能解引用**：不知道读几个字节
- **不能做指针运算**：不知道步长（gcc 扩展当作 1，非标准）
- 泛型代码：转成 `char *` 算地址，用 `memcpy` 搬字节
- `void **` 不是泛型指针，可以解引用

## 泛型 swap

```c
void swap_generic(void *a, void *b, size_t size) {
    unsigned char *p = a, *q = b;
    for (size_t i = 0; i < size; i++) {
        unsigned char t = p[i];
        p[i] = q[i];
        q[i] = t;
    }
}
void swap_ends(void *arr, size_t n, size_t size) {
    swap_generic(arr, (char *)arr + (n - 1) * size, size);
}
```

- 课程版本用 `char temp[size]` 加三次 `memcpy`：变长数组，`size` 大时撑爆栈

## memcpy 与 memmove

```c
void *memcpy(void *restrict dst, const void *restrict src, size_t n);
void *memmove(void *dst, const void *src, size_t n);
```

- `memcpy`：区域不能重叠，否则未定义
- `memmove`：允许重叠，按相对位置选复制方向
    - 目标在前：从前往后；目标在后：从后往前
- 整体右移一格：`memmove(a + 1, a, (n - 1) * sizeof a[0])`
- 确定不重叠用 `memcpy`（可任意顺序、更快），否则 `memmove`
- 长度以**字节**计：几乎总伴随 `sizeof`

## qsort：泛型接口的典范

```c
void qsort(void *base, size_t nmemb, size_t size,
           int (*compar)(const void *, const void *));

int cmp_int(const void *pa, const void *pb) {
    int a = *(const int *)pa, b = *(const int *)pb;
    return (a > b) - (a < b);    /* 不要写 a - b：会溢出 */
}
qsort(nums, 4, sizeof nums[0], cmp_int);
```

- `void *` 接收任何数组，`size` 用来算地址，比较函数由调用者提供
- 代价：没有类型检查，`size` 写错编译器不管
- 其他泛型：宏、C11 `_Generic`、C++ 模板

## 链表：头插需要二级指针

```c
typedef struct node { char *data; struct node *next; } node_t;

int push_front(node_t **head, const char *s) {
    node_t *n = malloc(sizeof *n);
    if (n == NULL) return -1;
    n->data = malloc(strlen(s) + 1);
    if (n->data == NULL) { free(n); return -1; }
    strcpy(n->data, s);
    n->next = *head;
    *head = n;          /* 改调用者的头指针 */
    return 0;
}
```

## 链表：遍历与释放

```c
for (const node_t *p = list; p != NULL; p = p->next)
    printf("%s -> ", p->data);

void list_free(node_t *p) {
    while (p != NULL) {
        node_t *next = p->next;   /* 先记下后继 */
        free(p->data);            /* 先释放节点拥有的数据 */
        free(p);
        p = next;
    }
}
```

- 释放后再读 `p->next`：使用已释放内存

## 链表：用二级指针统一删除

```c
void remove_if(node_t **head, int (*pred)(const char *)) {
    node_t **pp = head;              /* 指向“指向当前节点的指针” */
    while (*pp != NULL) {
        node_t *cur = *pp;
        if (pred(cur->data)) {
            *pp = cur->next;         /* 头节点、中间节点同样处理 */
            free(cur->data);
            free(cur);
        } else {
            pp = &cur->next;
        }
    }
}
```

- 递归写法简洁，但长链表会栈溢出

## 不透明类型实现 ADT

```c
/* strlist.h */
#ifndef STRLIST_H
#define STRLIST_H
typedef struct strlist strlist_t;     /* 只声明，不定义 */
strlist_t *strlist_create(void);
int  strlist_add_front(strlist_t *l, const char *s);  /* 复制 s */
void strlist_print(const strlist_t *l);
void strlist_free(strlist_t *l);
#endif
```

- 结构体定义只在 `strlist.c` 里：使用者只能持有指针
- 换实现不影响使用者；`FILE *` 是同样的思路

## 接口设计约定

- 加前缀（`strlist_`）：C 只有一个全局命名空间
    - 不要用下划线开头的名字（如 `struct _node`）：保留给实现
- 创建与销毁配对：谁分配谁释放
    - 注释写清所有权：复制字符串还是只存指针？
- `const` 标明只读参数
- 包含保护；源文件包含自己的头文件
- 分别编译再链接：见“汇编、目标文件、链接与装载”

## 数据结构不变式：Cord Lab

- cord（rope）：用二叉树表示字符串
    - 叶子：非空字符串 + 长度
    - 连接节点：两个非空孩子，长度 = 两孩子之和
    - `NULL` = 空串
- 拼接 $O(1)$：新建一个连接节点；`strcat` 是 $O(n+m)$
- 节点不可修改 → 可以放心共享子树
- 第一个任务：写 `is_cord` 检查全部规则，环形输入也要终止
- 每步操作前后 `assert(is_cord(c))`，结构一坏立刻发现

## 侵入式链表

```c
struct list_elem { struct list_elem *prev, *next; };
struct word_count {
    char *word;
    int count;
    struct list_elem elem;          /* 节点嵌在数据里 */
};
#define list_entry(ELEM, TYPE, MEMBER) \
    ((TYPE *)((char *)(ELEM) - offsetof(TYPE, MEMBER)))

struct word_count *wc = list_entry(e, struct word_count, elem);
```

- 成员地址减去成员偏移 = 外层结构体地址（Linux：`container_of`）

## 侵入式链表的好处

- 链表代码只操作 `list_elem`：一份代码服务所有类型
    - 不要 `void *`，不额外分配节点
- 一个对象可嵌多个 `list_elem`，同时挂在多个链表上
    - 进程控制块：既在“所有进程”里，又在“就绪队列”里
- Pintos 链表：头尾各一个哨兵，插入删除不必特判
- CS 162 HW 1：用 Pintos 链表做词频统计，为内核项目热身
- 用到了本小节几乎全部知识：`offsetof`、`char *` 运算、类型转换、宏

## 小结

- C 贴近机器、信任程序员：类型宽度依平台，变量不初始化，越界不检查
- `static` 改存储期或链接；`const` 是接口约定；`volatile` 只管编译器，不管线程
- 指针 = 存地址的变量；C 只按值传递，要改什么就传什么的地址
- 数组会退化为指针，传数组要传长度；字符串靠 `'\0'` 结尾
- 结构体组织数据，联合体共享内存，函数指针传递行为
- `void *` + 大小 + 函数指针 = C 的泛型；不透明类型 = C 的封装
