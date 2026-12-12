# 程序的机器级表示

## 一层神经网络编出来的样子

<!-- 大纲 数组与地址的机器级表示 -->

::: 上下
![](fig/addr.svg){width=55%}

```c
void layer1(const int w[HID][IN], const int b[HID], const int x[IN], int y[HID]) {
  for (int i = 0; i < HID; i++) {
    int acc = 0;
    for (int j = 0; j < IN; j++) acc += w[i][j] * x[j];
    acc = (acc >> SHIFT) + b[i];
    y[i] = acc > 0 ? acc : 0;
  }
}
```
:::

数组下标在机器级就是一个地址算式。实测这次调用执行 248 条指令，其中 192 条在内层循环的六条指令里。

## 多维数组与指针数组

::: 上下
![](fig/array.svg){width=55%}

```c
void layer1p(const int *const w[HID], const int b[HID], const int x[IN], int y[HID]) {
  for (int i = 0; i < HID; i++) {
    int acc = 0;
    for (int j = 0; j < IN; j++) acc += w[i][j] * x[j];
    acc = (acc >> SHIFT) + b[i];
    y[i] = acc > 0 ? acc : 0;
  }
}
```
:::

二维数组的行首地址是算出来的，指针数组的是读出来的。实测两版的指令条数几乎一样，差别在于每行多一次访存。

## 条件、循环与 switch 都只是在改写 PC

<!-- 大纲 条件、循环与 switch -->

::: {.并排 left=52%}
![](fig/flow.svg){width=100%}

```c
int activate(int kind, int v) {
  switch (kind) {
  case ACT_IDENT: return v;
  case ACT_RELU:  return v > 0 ? v : 0;
  case ACT_RELU6: return v > (6 << SHIFT) ? (6 << SHIFT) : (v > 0 ? v : 0);
  case ACT_ABS:   return v < 0 ? -v : v;
  case ACT_STEP:  return v > 0 ? (1 << SHIFT) : 0;
  case ACT_HALF:  return v >> 1;
  case ACT_NEG:   return -v;
  default:        return 0;
  }
}
```
:::

循环就是一条往回跳的条件分支，实测跳了 32 次；四次 ReLU 编成 `cmovs`，一个分支也没产生。七个 case 共用同样七条调度指令。

## 参数怎么传过去，返回值怎么回来

<!-- 大纲 过程调用与栈帧 -->

::: {.并排 left=52%}
![](fig/args.svg){width=100%}

```asm
call_nine:
        pushq   %rbp                    /* %rbp 由被调用者保存，用它记住原来的栈指针 */
        movq    %rsp, %rbp
        andq    $-16, %rsp              /* 先把栈指针对齐到 16 字节 */
        movl    $1, %edi                /* 第 1 到第 6 个参数走寄存器 */
        movl    $2, %esi
        movl    $3, %edx
        movl    $4, %ecx
        movl    $5, %r8d
        movl    $6, %r9d
        subq    $32, %rsp               /* 三个栈上参数占 24 字节，补到 32 以保持对齐 */
        movl    $7, (%rsp)              /* 第 7 个参数紧挨着返回地址，地址最低 */
        movl    $8, 8(%rsp)
        movl    $9, 16(%rsp)
        call    nine
        movq    %rbp, %rsp              /* 恢复栈指针与 %rbp，合同要求返回时它们原样 */
        popq    %rbp
        ret
```
:::

手写汇编按 ABI 把九个参数放好，C 写的函数原样收到了 1 到 9。那条 `subq $32,%rsp` 里有 8 个字节只为保持 16 字节对齐。

## 寄存器保存是一份双向的合同

::: 上下
![](fig/save.svg){width=55%}

```asm
probe_rbx:
        pushq   %rbx                    /* 本函数自己也要守这条约定 */
        movq    %rdi, %rax              /* %rdi 是第一个参数寄存器，马上要装 f 的参数 */
        movabsq $0x1234567812345678, %rbx
        movl    $-300, %edi
        call    *%rax
        movq    %rbx, %rax
        popq    %rbx
        ret
```
:::

守约定的那一版让 `%rbx` 里的记号完好回来，不守的让它变成 0。守约定多花 10 条指令，不守则让子进程被 11 号信号打死。

## 栈帧与递归

::: {.并排 left=48%}
![](fig/frame.svg){width=100%}

```c
int deep_down(int v, int n) {
  if (n == 0) {
    bottom_down = sp_now();
    return v;
  }
  return cell(deep_down(v, n - 1));
}
```

```c
int leaf_pick(const int *x, int k) {
  int t[IN];
  for (int j = 0; j < IN; j++) t[j] = (RW * x[j] >> SHIFT) + RB;
  return t[k & (IN - 1)];
}
```
:::

实测一层栈帧正好 16 字节，8 字节返回地址加 8 字节对齐填充。叶子函数连栈指针都不动，局部数组就放在红区里。

## 尾调用让栈不再长高

::: 上下
![](fig/tail.svg){width=58%}

```c
int deep_up(int v, int n) {
  if (n == 0) {
    bottom_up = sp_now();
    return v;
  }
  return deep_up(cell(v), n - 1);
}
```
:::

递归调用是不是最后一件事，决定那条 `call` 能不能换成 `jmp`。加上一个开关重编，实测一百万层里栈指针一个字节也没长。

## 手写汇编与内联汇编

<!-- 大纲 ABI 与混合编程 -->

::: 上下
![](fig/inline.svg){width=55%}

```c
int asm_declared(int v) {
  __asm__ volatile("movl $0, %%ebx" ::: "rbx");
  return v > 0 ? v : 0;
}

int asm_undeclared(int v) {
  __asm__ volatile("movl $0, %%ebx" : : :);
  return v > 0 ? v : 0;
}
```
:::

手写的隐藏层与 C 版本逐位相同，指令从 248 条降到 142 条。破坏列表写了，编译器就替你存 `%rbx`，没写就不存。

## 顺着帧指针链走回去

<!-- 大纲 汇编阅读与调试 -->

::: 上下
![](fig/bt.svg){width=55%}

```c
/* 顺着帧指针链往上走，把每一层的返回地址收起来。帧指针不再像一个栈地址时停下。 */
static int walk(void **out, int max) {
  struct frame *f = __builtin_frame_address(0);
  int n = 0;
  while (n < max && f != 0 && (char *)f->prev > (char *)f &&
         (char *)f->prev - (char *)f < (1 << 20)) {
    out[n++] = f->ret;
    f = f->prev;
  }
  return n;
}
```
:::

顺着帧指针链走一遍再查符号表，就得到了 `bcell bdeep bdeep bdeep main`。省掉帧指针重编，同一段代码一层也走不动。
