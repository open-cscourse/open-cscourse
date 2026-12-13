# 启动与裸机编程

## 复位之后取到的第一条指令

<!-- 大纲 裸机系统库例程 -->

::: {.并排 left=52%}
![](fig/reset.svg){width=100%}

```asm
_start:
  li    t0, 0x10000000
  la    t1, msg
1:
  lbu   t2, 0(t1)
  beqz  t2, 2f
  sb    t2, 0(t0)
  addi  t1, t1, 1
  j     1b
2:
  wfi
  j     2b
```
:::

一条指令都不借别人的：往 0x10000000 写一个字节就是输出一个字符。`.text` 一共 54 字节，10 条指令占 34 字节，结束只能靠死循环。

## 一句 `la sp` 的两种编法

::: {.并排 left=58%}
![](fig/pie.svg){width=100%}

```
加 -no-pie：
  auipc sp, 0x2
  mv    sp, sp

不加：
  auipc sp, 0x2
  ld    sp, -54(sp)
```
:::

默认编出来的是位置无关的可执行文件，栈顶地址要从全局偏移表里取，而裸机上没有人填那张表。实测 `sp` 成了零，第一次压栈就是存数访问异常。

## 入口要自己补上的那几样

::: {.并排 left=52%}
![](fig/entry.svg){width=96%}

```asm
.option push
.option norelax
  la    gp, __global_pointer$
.option pop
```

```asm
  la    t0, _bss_start
  la    t1, _bss_end
3:
  bgeu  t0, t1, 4f
  sd    zero, 0(t0)
  addi  t0, t0, 8
  j     3b
```
:::

编译器生成的代码指望着运行时环境替它做几件事，裸机上都得自己做。装 `gp` 之前必须关掉链接器松弛，否则这一条自己也会用上 `gp`。

## 三个接口撑起整个运行时库

::: 上下
![](fig/am.svg){width=68%}

```c
extern struct heap heap;              /* 标出可用堆区 */
void putch(char ch);                  /* 输出一个字符 */
void halt(int code);                  /* 终止机器，code 是退出状态 */
```
:::

把需求抽成与平台无关的接口，$n$ 个程序跑在 $m$ 个平台上，代码从 $n \times m$ 份降到 $n + m$ 份。有屏幕的机器上，这一层会长出画点与读键。

## 链接脚本把运行地址与装载地址分开

::: {.并排 left=52%}
![](fig/layout.svg){width=100%}

```ld
  . = ALIGN(8);
  _data_lma = .;

  .data DATA_RUN : AT(_data_lma) {
    _data_start = .;
    *(.data .data.*)
    *(.sdata .sdata.*)
    _data_end = .;
  }
```
:::

程序头表里这个段的虚拟地址是 0x80100000 而物理地址字段是 0x80000520。入口还必须排在映像最前面，因为 qemu 拿最低装入地址当起始地址。

## 固件先跑，再把机器交给内核

<!-- 大纲 计算机启动过程 -->

::: 上下
![](fig/boot.svg){width=72%}

```c
  register u64 a6 __asm__("a6") = fid;
  register u64 a7 __asm__("a7") = eid;
  __asm__ volatile ("ecall"
                    : "+r"(a0), "+r"(a1)
                    : "r"(a2), "r"(a6), "r"(a7)
                    : "memory");
```
:::

OpenSBI v1.6 占住 0x80000000 起的 325 KiB，把内核放到 0x80200000，以监管模式交接：a0 是 hart 编号，a1 是设备树地址，`satp` 是零。

## x86 一侧的启动链更长也更有历史

![](fig/x86boot.svg){width=96%}

第一条指令在 0xFFFFFFF0，处理器处在类似实模式的状态。传统路线把 512 字节的引导扇区读到 0x7C00，装不下文件系统代码所以要再分一级；UEFI 让固件自己认得 GPT 与 FAT，这一级就省了。

## 硬件长什么样是问出来的

<!-- 大纲 内核初始化与最小系统 -->

::: 上下
![](fig/fdt.svg){width=70%}

```c
        u64 base = cells(reg, ac), size = cells(reg + 4 * ac, sc);
        if (dtype && eq(dtype, "memory")) m->mem_base = base, m->mem_size = size;
        if (clist && compat(clist, clen, "ns16550a")) m->uart = base, m->uart_size = size;
        if (clist && compat(clist, clen, "sifive,test0")) m->test = base;
```
:::

同一个二进制在默认机器上报出 128 MiB 和一个 hart，加上 `-smp 4 -m 256M` 就报出 256 MiB 和四个 hart，不必重编。

## 一个最小的内核

::: {.并排 left=56%}
![](fig/minimal.svg){width=100%}

```asm
_start:
  bnez  a0, park
```

```c
  uart[LCR] = 0x80;
  uart[THR] = (unsigned char)(div & 0xff);
  uart[IER] = (unsigned char)(div >> 8);
  uart[LCR] = 0x03;
  uart[FCR] = 0x07;
```
:::

多核时只让 0 号 hart 往下走，其余的 `wfi` 等着；串口的基地址与输入时钟先问出来再配分频。叫醒它们要等特权级与陷入。
