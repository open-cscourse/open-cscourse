# C 语义、标准库与运行时环境

## 不链接标准库的程序从 _start 开始

<!-- 大纲 从入口到 main 再到退出 -->

::: 上下
![](fig/bare.svg){width=64%}

```c
__asm__(".globl _start\n"
        "_start:\n"
        "  xorl %ebp, %ebp\n"
        "  andq $-16, %rsp\n"
        "  call start_c\n");
```
:::

实测这个程序正文段只有 165 字节，里面没有 `main` 这个符号，ELF 头里的入口地址正好是 `_start`。同一句话交给 `printf` 写，静态链接之后正文段是 641227 字节。

## main 之前跑的是 .init_array 里的函数

::: 上下
![](fig/tomain.svg){width=86%}

```c
__attribute__((constructor(101))) static void early(void) { say("ctor-101"); }
__attribute__((constructor))      static void ctor(void)  { say("ctor-默认"); }
__attribute__((destructor))       static void dtor(void)  { say("dtor"); }
```
:::

编译器把这些函数的地址写进 `.init_array`，启动代码在调用 `main` 之前逐个调用。实测数组三项，优先级 101 的那个排在最前。

## exit 做三件事，_exit 一件也不做

::: 上下
![](fig/toexit.svg){width=68%}

```c
    if (fork() == 0) {
      printf("[这一行还在缓冲区里]");
      if (strcmp(argv[1], "exit") == 0) exit(0);
      _exit(0);
    }
```
:::

实测用 `exit` 结束时缓冲区里的那一行出来了，退出处理函数和析构函数也跑了一遍；用 `_exit` 时那一行彻底丢掉，清理一次也没跑。

## 流是一个描述符加一块缓冲区

<!-- 大纲 标准库：输入输出与错误处理 -->

::: 上下
![](fig/stdio.svg){width=70%}

```c
static void by_char(void) {
  set_buffering();
  for (int i = 0; i < LINES; i++)
    for (const char *p = "line _ of ten\n"; *p; p++) putchar(*p);
}
```
:::

同样写出 10 行共 140 字节，实测全缓冲下只发出 1 次 `write`，行缓冲下 10 次，无缓冲下逐字符写变成 140 次而整行写仍是 10 次。

## 缓冲区多大，系统调用就少多少

::: {.并排 left=46%}
![](fig/bufsize.svg){width=100%}

```c
  if (socketpair(AF_UNIX, SOCK_SEQPACKET, 0, sv) < 0) exit(2);
  fflush(NULL);
  pid_t pid = fork();
  if (pid < 0) exit(2);
  if (pid == 0) {
    close(sv[0]);
    dup2(sv[1], 1);
    close(sv[1]);
    body();
    exit(0);
  }
```
:::

把标准输出换成保留报文边界的套接字，一次 `write` 在读端就是一条报文，不用调试器也数得出来。实测次数正好是字节数除以缓冲区大小向上取整。

## 返回值说失败，errno 说原因

::: 上下
![](fig/errno.svg){width=72%}

```c
  errno = 0;
  FILE *f = fopen(j->path, j->mode);
  struct timespec nap = { 0, 50 * 1000 * 1000 };
  nanosleep(&nap, NULL);
```
:::

两个线程各让一个调用失败，睡一会儿再回头读自己的 `errno`。实测它们同时持有 2 和 21，三个线程的 `&errno` 互不相同，`errno` 确实具有线程存储期。

## 跳回来之后哪些局部变量还可信

::: 上下
![](fig/longjmp.svg){width=56%}

```c
  int plain = 0;
  volatile int kept = 0;
  static int persistent = 0;
  int untouched = 7;
  jmp_buf here;
  if (setjmp(here) == 0) {
    plain = 1;
    kept = 1;
    persistent = 1;
    longjmp(here, 1);
  }
```
:::

`longjmp` 只恢复寄存器不恢复内存，所以实测 `-O0` 下四个值都作数，`-O1` 起 `plain` 被当成被调用者保存寄存器恢复成了旧值。

## 标准只保证可观测行为一致

<!-- 大纲 抽象机与未定义行为 -->

```c
int alias(int *i, float *f) {
  *i = 1;
  *f = 0.0f;
  return *i;
}
```

C11 第 5.1.2.3 条只要求实现保证三件事：`volatile` 访问、程序结束时写进文件的数据、交互设备上的输入输出次序。第 6.5 条第 7 款规定一个对象只能通过与它有效类型相容的左值访问，违反它的程序编译器有权认定两个指针互不相干。

## 违反约定之后，返回值与内存对不上

```c
float bitcast(int bits) {
  float f;
  memcpy(&f, &bits, sizeof f);
  return f;
}
```

把同一块内存同时当成 `int *` 和 `float *` 传进去，实测 `-O2` 下函数返回 1 而内存里是 0，关掉严格别名则两者都是 0。想按另一种类型看同一串字节，合法的写法是用 `memcpy` 拷过去。

## 命令行与环境变量怎么交到程序手里

<!-- 大纲 运行时环境 -->

::: {.并排 left=52%}
![](fig/startup.svg){width=100%}

```c
static char *my_getenv(const char *name) {
  size_t n = strlen(name);
  for (char **p = environ; *p; p++)
    if (strncmp(*p, name, n) == 0 && (*p)[n] == '=') return *p + n + 1;
  return NULL;
}
```
:::

实测 `envp` 比 `argv` 高 `argc + 1` 项，并且与 `environ` 指向同一个数组。交出去的那一边只有低八位出得去，实测 `exit(300)` 外面收到 44。

## 一层一层的运行时环境

![](fig/levels.svg){width=86%}

把程序对机器的需求抽象成一组接口，每个平台各实现一次，$n \times m$ 份代码就降到 $n + m$ 份。只要接口不变，任何一层都能换掉，兼容层正是这样做出来的。
