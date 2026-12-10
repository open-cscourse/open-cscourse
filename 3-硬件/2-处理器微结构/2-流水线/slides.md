# 流水线

## 让多条指令的不同阶段同时进行

<!-- 大纲 流水线原理与五级流水线 -->

![](fig/timeline-compare.svg){width=88%}

单周期处理器的周期要容纳最慢的 lw，流水线把每条指令切成五段，周期只需容纳最慢的一段。一条指令的延迟没有缩短，但每个周期都有一条指令完成。

## 切成五级

::: 上下
![](fig/pipeline-0.svg){width=55%}

```c
// 四组流水线寄存器。live 为 1 表示其中是一条真正的指令，为 0 表示是一个气泡；
// 全部清零的结构体就是气泡，它的控制信号全为 0，不会改变任何状态。
typedef struct { int live; uint32_t pc, inst; } IFID;
typedef struct {
  int live; uint32_t pc, ra, rb, imm; Ctrl c; int sub; uint32_t rd, rs1, rs2;
} IDEX;
typedef struct { int live; uint32_t res, sdata; Ctrl c; uint32_t rd; } EXMEM;
typedef struct { int live; uint32_t wb; Ctrl c; uint32_t rd; } MEMWB;

static IFID ifid;
static IDEX idex;
static EXMEM exmem;
static MEMWB memwb;
```
:::

四组流水线寄存器保存一条指令在下一级还需要的全部信息，控制信号也跟着指令一起向后传。全部清零的结构体就是气泡，它不改变任何状态。

## 从后往前更新

::: {.并排 left=50%}
![](fig/order.svg){width=100%}

```c
  IFID f = ifid; IDEX d = idex; EXMEM e = exmem; MEMWB m = memwb;

  // WB：寄存器堆在前半个周期写入，所以后面的译码级在同一个周期里就能读到新值
  if (m.c.regwen && m.rd != 0) x[m.rd] = m.wb;
  retired += m.live;

  // MEM：访问数据存储器，并在这一级选出最终写回寄存器的值
  uint32_t rdata = DMEM(e.res);
  if (e.c.memrw) DMEM(e.res) = e.sdata;
  memwb = (MEMWB){ e.live, e.c.wbsel == WB_MEM ? rdata : e.res, e.c, e.rd };

  // EX：ALU、分支判断
  uint32_t a = d.c.asel ? d.pc : d.ra;
  uint32_t b = d.c.bsel ? d.imm : d.rb;
  uint32_t alu = d.sub ? a - b : a + b;
  int taken = d.c.jump || (d.c.branch && d.ra == d.rb);
  exmem = (EXMEM){ d.live, d.c.wbsel == WB_PC4 ? d.pc + 4 : alu, d.rb, d.c, d.rd };
```
:::

各级只读本周期开始时的副本，写回级排在最前面，因此寄存器堆相当于前半拍写、后半拍读。代码只列出前三级，其余见 code/p0.c。

## 理想流水线

::: {.并排 left=47%}
![](fig/timeline-ideal.svg){width=100%}

```python
# 理想流水线用：数据相关的两条指令之间至少隔两条，分支后面补两个 nop
SUM_NOP = [addi(1, 0, 0), addi(2, 0, 10), NOP, NOP,
           add(1, 1, 2), addi(2, 2, -1), NOP, NOP,
           beq(2, 0, 24), NOP, NOP, beq(0, 0, -28), NOP, NOP,
           sw(1, 512, 0), lw(3, 512, 0)]
```
:::

靠程序员手工插入 nop，让相互依赖的指令相隔至少两条，并在每条分支后面补两条。这个程序在流水线上得到与单周期处理器相同的结果。

## 数据冒险

<!-- 大纲 数据冒险 -->

::: {.并排 left=47%}
![](fig/timeline-hazard.svg){width=100%}

```python
RAW = [addi(1, 0, 5), addi(2, 1, 1), add(3, 1, 2), sw(3, 512, 0)]
```

```python
    wrong("p0", RAW, 4, "连续相关", "x1=5 x2=1"),
```
:::

去掉 nop 之后，后面的指令在第 3、4 个周期读寄存器，而 addi 要到第 5 个周期才写入，读到的是旧值，所以得到 x2=1 而不是 6。

## 用停顿解决数据冒险

::: {.并排 left=50%}
![](fig/timeline-stall.svg){width=100%}

```c
  // 冒险检测：这条指令要读的寄存器，如果正被 EX 或 MEM 级里的指令写，就停顿
  int use1 = !c.asel || c.branch;
  int use2 = !c.bsel || c.memrw || c.branch;
  int stall = (use1 && (writes(d.c, d.rd, rs1) || writes(e.c, e.rd, rs1))) ||
              (use2 && (writes(d.c, d.rd, rs2) || writes(e.c, e.rd, rs2)));
  if (stall) idex = (IDEX){0};
  else idex = (IDEX){ f.live, f.pc, x[rs1], x[rs2], imm, c, sub, rd, rs1, rs2 };

  // IF：停顿时 IF/ID 和 PC 都保持不变，下个周期重新译码同一条指令
  if (!stall) ifid = (IFID){ 1, pc, imem[pc / 4] };
  if (taken) pc = alu;
  else if (!stall) pc = pc + 4;
```
:::

译码级发现源寄存器正被执行级或访存级的指令写，就让 PC 和 IF/ID 保持不变，并向执行级送一个气泡。

## 冒险检测单元与停顿

![](fig/pipeline-1.svg){width=100%}

冒险检测单元比较译码级的源寄存器编号与 ID/EX、EX/MEM 的目的寄存器编号，发现冲突时让 PC 与 IF/ID 保持，并清空 ID/EX。

## 前递

::: {.并排 left=50%}
![](fig/timeline-fwd.svg){width=100%}

```c
// 前递选择器：r 是要读的寄存器编号，v 是译码级读出的旧值。
// 如果更早的指令还没写回但已经算出了结果，就直接取它的结果，更近的指令优先。
static uint32_t fwd(uint32_t r, uint32_t v, EXMEM e, MEMWB m) {
  if (r != 0 && e.c.regwen && e.rd == r) return e.res;
  if (r != 0 && m.c.regwen && m.rd == r) return m.wb;
  return v;
}
```
:::

结果在执行级结束时就已算出，直接送回 ALU 的输入，不必等到写回。两个来源里更近的那一条优先。

## 前递通路

::: 上下
![](fig/pipeline-2.svg){width=62%}

```c
  // EX：ALU、分支判断
  uint32_t ra = fwd(d.rs1, d.ra, e, m), rb = fwd(d.rs2, d.rb, e, m);
  uint32_t a = d.c.asel ? d.pc : ra;
  uint32_t b = d.c.bsel ? d.imm : rb;
  uint32_t alu = d.sub ? a - b : a + b;
  int taken = d.c.jump || (d.c.branch && ra == rb);
  exmem = (EXMEM){ d.live, d.c.wbsel == WB_PC4 ? d.pc + 4 : alu, rb, d.c, d.rd };
```
:::

执行级的两个操作数各加一个选择器，也用前递后的值做分支比较和写存储器的数据。有了前递，停顿不再需要。

## load-use 冒险

::: {.并排 left=50%}
![](fig/timeline-lu.svg){width=100%}

```c
  // 冒险检测：EX 级是 lw，而本条指令要读它的目标寄存器，就停顿一个周期
  int use1 = !c.asel || c.branch;
  int use2 = !c.bsel || c.memrw || c.branch;
  int stall = d.c.wbsel == WB_MEM && ((use1 && writes(d.c, d.rd, rs1)) ||
                                      (use2 && writes(d.c, d.rd, rs2)));
  if (stall) idex = (IDEX){0};
  else idex = (IDEX){ f.live, f.pc, x[rs1], x[rs2], imm, c, sub, rd, rs1, rs2 };
```
:::

lw 的数据要到访存级结束才有，紧随其后的指令只能停顿一个周期，再从 MEM/WB 前递。

## load-use 的检测逻辑

![](fig/pipeline-3.svg){width=100%}

冒险检测单元回到流水线里，只处理 ID/EX 里是 lw 的这一种情况。

## 预测不跳转与冲刷

<!-- 大纲 控制冒险与冲刷 -->

::: {.并排 left=50%}
![](fig/timeline-flush.svg){width=100%}

```c
  if (stall || taken) idex = (IDEX){0};
  else idex = (IDEX){ f.live, f.pc, x[rs1], x[rs2], imm, c, sub, rd, rs1, rs2 };

  // IF：默认预测不跳转，一直顺序取指；EX 级发现要跳转时，把已经取进来的两条指令冲刷掉。
  // 停顿时 IF/ID 和 PC 都保持不变，下个周期重新译码同一条指令。
  if (taken) { ifid = (IFID){0}; pc = alu; }
  else if (!stall) { ifid = (IFID){ 1, pc, imem[pc / 4] }; pc = pc + 4; }
```
:::

取指级一律顺序取指，分支在执行级成立时，把已经取进来的两条错误路径指令换成气泡，PC 改为目标地址。分支不成立则没有损失。

## 冲刷的数据通路

![](fig/pipeline-4.svg){width=100%}

比较器的结果同时控制 PCSel 与冲刷。求和循环现在不再需要手工插入的 nop，43 条指令用 67 个周期，CPI 为 1.56。

## 精确异常

<!-- 大纲 精确异常 -->

::: {.并排 left=50%}
![](fig/timeline-exc.svg){width=100%}

```c
  // WB：异常在这里统一处理。指令走到这里，说明它前面的指令都已经完成
  int wbflush = 0; uint32_t wbtarget = 0;
  if (m.cause) {
    mepc = m.pc; mcause = m.cause;
    wbflush = 1; wbtarget = mtvec;
  } else {
    if (m.c.regwen && m.rd != 0) x[m.rd] = m.wb;
    retired += m.live;
    if (m.sysop == SYS_MRET) { wbflush = 1; wbtarget = mepc; }
  }
```
:::

异常随指令走到写回级再统一处理，此时前面的指令都已完成。写 mepc 和 mcause，PC 改为 mtvec，并清空所有流水线寄存器。

## 精确异常的其他部分

::: 上下
![](fig/pipeline-5.svg){width=62%}

```c
  // 写回级发现异常（或执行 mret）时，更年轻的指令全部作废，从新的 PC 重新取指
  if (wbflush) {
    ifid = (IFID){0}; idex = (IDEX){0}; exmem = (EXMEM){0}; memwb = (MEMWB){0};
    pc = wbtarget;
  }
```
:::

译码级识别非法指令和 ecall，并把控制信号清零；cause 与 pc 随指令传到写回级。若写回级发生了异常，访存级里更年轻的 sw 不得写存储器。

## CPI 与流水线深度

<!-- 大纲 CPI 与真实的流水线核 -->

::: {.并排 left=50%}
![](fig/cpi.svg){width=100%}

```python
T, OVERHEAD = 800, 20
BRANCH_FLUSH = 0.1

def time_per_instruction(n):
    cycle = T / n + OVERHEAD
    penalty = round(0.6 * n) - 1
    cpi = 1 + BRANCH_FLUSH * penalty
    return cycle, cpi, cycle * cpi
```
:::

每一步演进都在降低 CPI，最终流水线比单周期处理器快约 2.6 倍。继续加深流水线，周期变短但冲刷的损失增大，简化模型里每条指令的时间在 20 级附近最小。

## 真实的顺序流水线核

![](fig/cores.svg){width=80%}

Rocket 沿用经典的五级流水线，Ibex 默认只有两级，CVA6 有六级。越浅的流水线越省面积，越深的越能提高频率。
