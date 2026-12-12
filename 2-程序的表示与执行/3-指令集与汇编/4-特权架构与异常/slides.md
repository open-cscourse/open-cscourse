# 特权架构与异常

## 一个只会算的解释器

<!-- 大纲 控制状态寄存器与异常分类 -->

::: {.并排 left=56%}
![](fig/machine-0.svg){width=100%}

```c
  switch (op) {
    case 0x33: if (rd) x[rd] = BITS(inst, 30, 30) ? a - b : a + b; break;
    case 0x13: if (rd) x[rd] = a + immI; break;
    case 0x03: if (rd) x[rd] = MEM(a + immI); break;
    case 0x23: MEM(a + immS) = b; break;
    case 0x63: if (f3 ? a != b : a == b) pc = here + immB; break;
    case 0x6f: if (rd) x[rd] = here + 4; pc = here + immJ; break;
    default: stop = 1; why = "illegal";
```
:::

求和的程序用 34 条指令算出 55。但是插进一条不认识的指令，机器就在第 34 条上停住，后面的代码再也没有机会执行。

## 控制状态寄存器

::: {.并排 left=56%}
![](fig/machine-1.svg){width=100%}

```c
static int csr_access(uint32_t inst) {
  uint32_t a = BITS(inst, 31, 20), f3 = BITS(inst, 14, 12);
  uint32_t rd = BITS(inst, 11, 7), rs1 = BITS(inst, 19, 15), *p = csr_addr(a);
  int write = (f3 == 1 || rs1 != 0);
  if (f3 < 1 || f3 > 3) return 0;
  if (!p || (write && BITS(a, 11, 10) == 3)) return 0;
  uint32_t old = *p, v = x[rs1];
  if (f3 == 1) *p = v;
  else if (write) *p = f3 == 2 ? old | v : old & ~v;
  if (rd) x[rd] = old;
  return 1;
}
```
:::

三条指令都是读改写，所以改一位而不碰其余各位只要一条指令。程序现在能读写这四个寄存器了，硬件还不会自己动它们。

## 三条读改写指令与三条固定编码的指令

![](fig/system.svg){width=76%}

CSR 地址这 12 位本身带着权限信息，最高两位是 11 的寄存器只读，接着两位给出能访问它的最低特权级。

## 让硬件自己陷入

::: {.并排 left=56%}
![](fig/machine-2.svg){width=100%}

```c
static void trap(uint32_t cause, uint32_t epc) {
  if (mtvec == 0) { stop = 1; why = "no-handler"; return; }
  mepc = epc;
  mcause = cause;
  mstatus = (mstatus & ~MPIE) | ((mstatus & MIE) << 4);
  mstatus &= ~MIE;
  pc = mtvec;
}

static void mret(void) {
  mstatus = (mstatus & ~MIE) | ((mstatus & MPIE) >> 4);
  mstatus |= MPIE;
  pc = mepc;
}
```
:::

硬件把出事指令的地址写进 mepc、原因写进 mcause，再把 PC 换成 mtvec。处理程序把 mepc 加 4 再 mret，那条非法指令就被跳过。

## 环境调用、断点与内存屏障

::: {.并排 left=58%}
![](fig/mcause.svg){width=100%}

```c
    case 0x0f: break;
    case 0x73:
      if (inst == 0x00000073) trap(ECALL, here);
      else if (inst == 0x00100073) trap(BREAKPOINT, here);
      else if (inst == 0x30200073) mret();
      else if (!csr_access(inst)) trap(ILLEGAL, here);
      break;
    default: trap(ILLEGAL, here);
```
:::

三者走同一条硬件通路，区别只在写进 mcause 的编号上。fence 不改变任何一个值，只约束访存在别人看来的先后次序。

## 计时器中断在两条指令之间被接受

::: {.并排 left=58%}
![](fig/interrupt.svg){width=100%}

```c
void step(void) {
  MEM(MTIME)++;
  if (MEM(MTIME) >= MEM(MTIMECMP)) mip |= MTIP;
  else mip &= ~MTIP;
  if ((mstatus & MIE) && (mie & mip & MTIP)) {
    trap(INTR | TIMER, pc);
    return;
  }
```
:::

实测第 39 条指令做完、第 40 条还没开始时中断被接受，mepc 是 36。处理程序不能把 mepc 加 4，它要做的是让挂起位落下。

## 精确异常对指令集的要求

<!-- 大纲 异常响应与陷入流程 -->

::: {.并排 left=62%}
![](fig/precise.svg){width=100%}

```c
    default:
      if (strcmp(mode, "late") != 0) trap(ILLEGAL, here);
      else { late_cause = ILLEGAL; late_epc = here; defer = 2; }
```
:::

异常推迟一条指令才被接受，返回之后那条加一的指令就被执行了第二次，实测 x11 从 1 变成 2。软件模拟指令、缺页重执行、调试器单步都建立在这个承诺上。

## 一次陷入与一次返回，硬件各做了什么

![](fig/trap.svg){width=92%}

MPIE 与 MPP 记下被打断的程序原来开没开中断、原来跑在哪一级，否则返回时无从知道该回到什么状态。通用寄存器一个也没保存。

## 特权级与硬件保护

<!-- 大纲 特权级与硬件保护 -->

![](fig/priv.svg){width=86%}

高特权级能访问低特权级的全部寄存器，反过来不行。从低特权级进到高特权级只有陷入这一条路，入口由高特权级事先设好。
