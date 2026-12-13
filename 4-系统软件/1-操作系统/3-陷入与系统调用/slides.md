# 陷入与系统调用

## 一个映像里的内核与它的应用

<!-- 大纲 隔离与特权级 -->

::: {.并排 left=45%}
![](fig/flat.svg){width=100%}

```c
static void app(void) {
  ktab.uid = 0;
  ktab.allowed = ~0UL;
  *(volatile unsigned char *)UART_BASE = '!';
  ktab.calls = 0;
#ifdef APP_HALT
  halt(9);
#endif
}
```
:::

应用与内核同在机器模式上，改内核账本、绕过内核写串口、关掉整台机器，四件事一件也没有被挡住。它们之间唯一的边界是一条 `call` 指令。

## 硬件做的那五样与入口补上的三十一样

<!-- 大纲 陷入处理的底层机制 -->

::: {.并排 left=45%}
![](fig/vec.svg){width=100%}

```asm
kernelvec:
  addi  sp, sp, -272
  sd    a0, 80(sp)
  mv    a0, sp
  SAVEALL a0
  addi  t0, a0, 272
  sd    t0, 16(a0)
  csrr  t0, mepc
  sd    t0, 264(a0)
  call  kerneltrap
```
:::

硬件只写 `mepc`、`mcause`、`mtval` 与 `mstatus` 再把 `pc` 换成 `mtvec`，三十二个通用寄存器一个也不保存，所以入口的第一件事是先腾出一个可用的寄存器。

## 用非法指令异常做出机器没有的指令

::: {.并排 left=45%}
![](fig/emulate.svg){width=100%}

```c
  if (cause == CAUSE_ILLEGAL && (inst & 0x7f) == 0x0b) {
    int rd = (inst >> 7) & 31, rs1 = (inst >> 15) & 31;
    if (rd) tf->x[rd] = popcount(tf->x[rs1]);
    tf->epc += 4;
    return tf;
  }
```
:::

处理程序自己把指令译一遍，算好结果写进现场，再回到它的下一条。一千次下来靠陷入模拟 354010 拍，在本地算 236775 拍，每次多出 117 拍。

## `mret` 降一级，窗口只开在用户那一段

::: {.并排 left=45%}
![](fig/user.svg){width=100%}

```c
void usertrapret(struct trapframe *tf) {
  u64 st = CSRR(mstatus);
  st &= ~MSTATUS_MPP;
  st |= MSTATUS_MPIE;
  CSRW(mstatus, st);
  userret(tf);
}
```

```c
void pmp_user(u64 lo, u64 hi) {
  CSRW(pmpaddr0, lo >> 2);
  CSRW(pmpaddr1, hi >> 2);
  CSRW(pmpcfg0, 0x0FUL << 8);
}
```
:::

把 `mstatus` 的 MPP 清成 00 再 `mret` 就降到用户模式，保护窗口只覆盖用户那一段。四次试探分别得到 7、2、7、2 号陷入，一次也没有得手。

## `ecall` 开出来的那条合法通路

<!-- 大纲 系统调用的实现 -->

::: {.并排 left=45%}
![](fig/ecall.svg){width=100%}

```c
  if (cause == CAUSE_ECALL_U) {
    u64 nr = tf->x[R_A7];
    calls++;
    tf->epc += 4;
    tf->x[R_A0] = nr < NSYS ? (u64)systab[nr](tf->x[R_A0], tf->x[R_A1])
                            : (u64)-38L;
    usertrapret(tf);
  }
```
:::

调用号从现场的 `a7` 取出，先与表长比一比再查分发表，返回值写回现场的 `a0`，`epc` 加 4 回到 `ecall` 的下一条。一次往返实测 133 拍，普通函数调用 6 拍。

## 用户指针的边界只能由内核自己查

::: {.并排 left=45%}
![](fig/ptr.svg){width=100%}

```c
static int copyin(char *dst, u64 src, u64 len) {
  if (len > 64) return -1;
  if (src + len < src) return -1;
  if (src < (u64)_user_start || src + len > (u64)_user_end) return -1;
  for (u64 i = 0; i < len; i++) dst[i] = *(volatile char *)(src + i);
  return 0;
}
```
:::

内核解引用用户指针时用的是自己的权限，不查边界就会替用户读出内核的数据，或者被一个不存在的地址打死。查过之后两个越界指针都返回 $-1$ 并把 `errno` 置成 14。

## x86-64 上的 `syscall` 与 `sysret`

::: 上下
![](fig/x86.svg){width=82%}

```c
  register long r10 __asm__("r10") = d;
  register long r8 __asm__("r8") = e;
  register long r9 __asm__("r9") = f;
  __asm__ volatile ("syscall"
                    : "+r"(rax)
                    : "r"(rdi), "r"(rsi), "r"(rdx), "r"(r10), "r"(r8), "r"(r9)
                    : "rcx", "r11", "memory");
  return rax;
```
:::

指令编码只有两个字节 `0f 05`。第四个参数走 `r10` 而不是 `rcx`，因为硬件要拿 `rcx` 存返回地址、拿 `r11` 存标志寄存器，`sysret` 再把两者装回去。

## 不进内核就返回的那条路

::: {.并排 left=45%}
![](fig/vdso.svg){width=100%}

```c
      if (kind == 0) clock_gettime(CLOCK_MONOTONIC, &t);
      else sys6(SYS_clock_gettime, CLOCK_MONOTONIC, (long)&t, 0, 0, 0, 0);
```
:::

vDSO 的那一页映在本进程的地址空间里，读时间因此不必越过特权级的分界。本机实测这条路 29.5 纳秒，自己发 `syscall` 的那条 962.2 纳秒。

## 计时器中断与 `ecall` 共用一套机制

::: 上下
![](fig/intr.svg){width=94%}

```c
  if (cause == (CAUSE_INTR | CAUSE_TIMER_M)) {
    timer(tf);
    usertrapret(tf);
  }
  if (cause == CAUSE_ECALL_U) {
    u64 nr = tf->x[R_A7];
    tf->epc += 4;
```
:::

同步的陷入要往下走一条，异步的中断必须原地回去重做，别的地方几乎一样。二十万次加法里收到 222 次计时器中断，其中 20 次打在内核自己身上。
