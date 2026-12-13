# 设备驱动与输入输出

## 每送一个字节，先读一次状态寄存器

<!-- 大纲 设备与驱动程序 -->

::: 上下
![](fig/regs.svg){width=88%}

```c
static void tx_poll(char ch) {
  while (lsr_reads++, !(uart[R_LSR] & LSR_TX_IDLE));
  uart[R_THR] = (u8)ch;
}
```
:::

实测 56 个字节读了 56 次状态寄存器共 621 拍。qemu 的串口瞬时就绪，真机上 115200 波特一个字节要 86.8 微秒，1 GHz 的处理器得为它空转约 86805 拍。

## 给串口开中断，让它来找处理器

::: {.并排 left=58%}
![](fig/intr.svg){width=100%}

```c
static void uart_intr_on(void) {
  *PLIC_PRIO(UART_IRQ) = 1;
  *PLIC_THRESH(PLIC_CTX_M0) = 0;
  *PLIC_ENABLE(PLIC_CTX_M0) |= 1u << UART_IRQ;
  uart[R_IER] = IER_TX;
  CSRS(mie, MIE_MEIE);
  CSRS(mstatus, MSTATUS_MIE);
}
```
:::

设备、中断控制器、处理器三处同时放行才会有中断。同样 56 个字节要 57 次中断共 6400 拍，每次 112 拍，比轮询贵十倍，因为这台机器的串口根本不用等。

## 一条请求三个描述符，搬运交给设备

::: 上下
![](fig/vq.svg){width=78%}

```c
  d->desc[0] = (struct vq_desc){ (u64)h, sizeof *h, D_NEXT, 1 };
  d->desc[1] = (struct vq_desc){ (u64)buf, len,
                                 (u16)(D_NEXT | (h->type == BLK_T_IN ? D_WRITE : 0)), 2 };
  d->desc[2] = (struct vq_desc){ (u64)st, 1, D_WRITE, 0 };
```
:::

一个描述符只能整段地由设备读或者由设备写，所以命令、数据与回执各占一个。驱动下发占 58 拍、回收占 25 拍，4096 个字节的搬运一拍也不用处理器出力。

## 三种办法的每字节开销

![](fig/cost.svg){width=92%}

轮询的指令很便宜，贵的是它后面那条灰色的空等；中断把空等变成零，代价是每字节 114 拍的固定开销；直接存储器访问把这笔开销摊到成千上万个字节上。

## 一张函数指针表接住三个设备

::: 上下
![](fig/table.svg){width=92%}

```c
struct dev_ops {
  const char *name;
  char kind;                          /* 'c' 是字符设备，'b' 是块设备 */
  u32 grain;                          /* 一次读写的粒度，字符设备是 1 */
  long (*read)(void *dst, u64 off, u32 len);
  long (*write)(const void *src, u64 off, u32 len);
  long (*ioctl)(u32 cmd, u64 arg);
};
```
:::

块设备拒绝 100 字节与偏移 1 的请求，字符设备根本不看偏移：两者的界线在接口上而不在硬件上。查表分派每次比三个分支的判断多两拍，换来上层与设备种类脱钩。

## 终端比串口多一层行规程

![](fig/tty.svg){width=86%}

规范模式下送进去五个字节读出三个，擦除字符在行规程里就被用掉了；写出去的换行按 `ONLCR` 变成回车加换行。改成原始模式，同一串字节原样进出。

## 把请求做大是最便宜的优化

<!-- 大纲 块设备与磁盘调度 -->

![](fig/blksize.svg){width=72%}

一次读 4 KiB 时 5.08 MiB/s，256 KiB 时 157.17 MiB/s。相邻的 256 次缓冲读在设备上只变成 11 次请求，散开的仍是 255 次，耗时相差近百倍。

## 四种排序策略的磁头轨迹

![](fig/sched.svg){width=58%}

先来先服务让磁头横跨盘面 3460 个柱面，最短寻道优先 1375 却会饿死远处的请求，电梯算法 1335 且不饿死谁，循环扫描 1978 换来更均匀的等待。

## 同一组调用落在四类对象上

<!-- 大纲 虚拟文件系统 -->

![](fig/vfs.svg){width=82%}

设备文件只记着一对编号，主设备号找驱动、次设备号由驱动自己解释；`/proc` 下的内容在被读的那一刻才算出来，`stat` 报的大小是 0 而 `read` 返回 22 个字节。

## 中断风暴、批量化与两段式处理

<!-- 大纲 中断的代价与两段式处理 -->

![](fig/twohalf.svg){width=88%}

一次中断 113 拍里有 77 拍只是进出陷入。一次灌满 16 字节的队列把中断压到六分之一，而处理函数最长的一次涨了六倍，这正是慢活要推到后半段去做的理由。
