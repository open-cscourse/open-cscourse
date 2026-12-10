# 计算机组成与单周期处理器

## 计算机由状态和组合逻辑构成

<!-- 大纲 计算机由状态和组合逻辑构成 -->

![](fig/framework.svg){width=74%}

组合逻辑读入当前状态并算出下一状态，时钟沿到来时所有状态同时被改写。处理器的状态由 PC、寄存器和内存组成，指令集手册规定了这些状态如何转移。

## 只会数数的机器

<!-- 大纲 从只会数数的机器到执行第一条指令 -->

::: {.并排 left=40%}
![](fig/datapath-0.svg){width=62%}

```c
void step(void) {
  pc = pc + 4;
}
```
:::

最简单的状态机只有寄存器 PC 和一个加法器，每个时钟沿 PC 增加 4。

## 取出指令

::: {.并排 left=48%}
![](fig/datapath-1.svg){width=100%}

```c
void step(void) {
  uint32_t inst = imem[pc / 4];
  (void)inst;
  pc = pc + 4;
}
```
:::

指令存储器的读是组合的，PC 送到地址端之后，指令随即出现在输出端。

## 执行 add

::: {.并排 left=48%}
![](fig/datapath-2.svg){width=100%}

```c
void step(void) {
  uint32_t inst = imem[pc / 4];
  uint32_t rd  = BITS(inst, 11, 7);
  uint32_t rs1 = BITS(inst, 19, 15);
  uint32_t rs2 = BITS(inst, 24, 20);
  uint32_t a = x[rs1], b = x[rs2];
  uint32_t alu = a + b;
  if (rd != 0) x[rd] = alu;
  pc = pc + 4;
}
```
:::

R 型指令的字段位置固定，拆出寄存器编号在硬件上只是接线。寄存器堆的两个读口是组合的，写口在时钟沿写入。

## 加入立即数

<!-- 大纲 立即数、访存与跳转 -->

::: {.并排 left=48%}
![](fig/datapath-3.svg){width=100%}

```c
void step(void) {
  uint32_t inst = imem[pc / 4];
  uint32_t op  = BITS(inst, 6, 0);
  uint32_t rd  = BITS(inst, 11, 7);
  uint32_t rs1 = BITS(inst, 19, 15);
  uint32_t rs2 = BITS(inst, 24, 20);
  uint32_t imm = SEXT(BITS(inst, 31, 20), 12);

  int bsel = (op == 0x13);

  uint32_t a = x[rs1];
  uint32_t b = bsel ? imm : x[rs2];
  uint32_t alu = a + b;
  if (rd != 0) x[rd] = alu;
  pc = pc + 4;
}
```
:::

addi 的 12 位立即数经符号扩展后送入 ALU，选择器 BSel 由第一个控制信号驱动，电路从此分为数据通路和控制逻辑。

## 访问内存

::: {.并排 left=48%}
![](fig/datapath-4.svg){width=100%}

```c
  // 控制信号
  int immsel = (op == 0x23);
  int bsel   = (op != 0x33);
  int memrw  = (op == 0x23);
  int wbsel  = (op == 0x03);
  int regwen = (op != 0x23);

  // 数据通路
  uint32_t imm = immsel ? immS : immI;
  uint32_t a = x[rs1];
  uint32_t b = bsel ? imm : x[rs2];
  uint32_t alu = a + b;
  uint32_t rdata = DMEM(alu);
  if (memrw) DMEM(alu) = x[rs2];
  uint32_t wb = wbsel ? rdata : alu;
  if (regwen && rd != 0) x[rd] = wb;
  pc = pc + 4;
```
:::

lw 和 sw 用 ALU 计算地址，数据存储器和写回选择器随之加入，控制信号增加到五个。

## 条件分支

::: {.并排 left=42%}
![](fig/datapath-5.svg){width=100%}

```c
  // 控制信号
  int immsel = op == 0x23 ? 1 : op == 0x63 ? 2 : 0;
  int asel   = (op == 0x63);
  int bsel   = (op != 0x33);
  int memrw  = (op == 0x23);
  int wbsel  = (op == 0x03);
  int regwen = (op != 0x23 && op != 0x63);
  int pcsel  = (op == 0x63 && breq);

  // 数据通路
  uint32_t imms[] = { immI, immS, immB };
  uint32_t imm = imms[immsel];
  uint32_t a = asel ? pc : x[rs1];
  uint32_t b = bsel ? imm : x[rs2];
  uint32_t alu = a + b;
  uint32_t rdata = DMEM(alu);
  if (memrw) DMEM(alu) = x[rs2];
  uint32_t wb = wbsel ? rdata : alu;
  if (regwen && rd != 0) x[rd] = wb;
  pc = pcsel ? alu : pc + 4;
```
:::

比较器判断两个寄存器是否相等，ALU 在 ASel 选中 PC 时计算跳转目标，只有 beq 的比较结果为相等时 PCSel 才选择跳转目标。

## 函数调用

::: {.并排 left=42%}
![](fig/datapath-6.svg){width=100%}

```c
  // 控制信号
  int immsel = op == 0x23 ? 1 : op == 0x63 ? 2
             : op == 0x6f ? 3 : 0;
  int asel   = (op == 0x63 || op == 0x6f);
  int bsel   = (op != 0x33);
  int memrw  = (op == 0x23);
  int wbsel  = op == 0x03 ? 1 : op == 0x6f ? 2 : 0;
  int regwen = (op != 0x23 && op != 0x63);
  int pcsel  = (op == 0x63 && breq) || op == 0x6f;

  // 数据通路
  uint32_t imms[] = { immI, immS, immB, immJ };
  uint32_t imm = imms[immsel];
  uint32_t a = asel ? pc : x[rs1];
  uint32_t b = bsel ? imm : x[rs2];
  uint32_t alu = a + b;
  uint32_t rdata = DMEM(alu);
  if (memrw) DMEM(alu) = x[rs2];
  uint32_t wbs[] = { alu, rdata, pc + 4 };
  uint32_t wb = wbs[wbsel];
  if (regwen && rd != 0) x[rd] = wb;
  pc = pcsel ? alu : pc + 4;
```
:::

jal 跳转到 PC 加偏移处，同时把返回地址 PC + 4 写入 rd，写回选择器因此增加了一路输入。

## 把控制信号收进一张表

<!-- 大纲 控制存储器与异常 -->

::: 上下
![](fig/datapath-7.svg){width=46%}

```c
static const Ctrl rom[128] = {             // 控制存储器，以 7 位操作码为地址
  //         immsel  asel bsel alusel     memrw regwen wbsel   branch jump
  [0x33] = { IMM_I,  0,   0,   ALU_FUNCT, 0,    1,     WB_ALU, 0,     0 },  // add, sub
  [0x13] = { IMM_I,  0,   1,   ALU_ADD,   0,    1,     WB_ALU, 0,     0 },  // addi
  [0x03] = { IMM_I,  0,   1,   ALU_ADD,   0,    1,     WB_MEM, 0,     0 },  // lw
  [0x23] = { IMM_S,  0,   1,   ALU_ADD,   1,    0,     WB_ALU, 0,     0 },  // sw
  [0x63] = { IMM_B,  1,   1,   ALU_ADD,   0,    0,     WB_ALU, 1,     0 },  // beq
  [0x6f] = { IMM_J,  1,   1,   ALU_ADD,   0,    1,     WB_PC4, 0,     1 },  // jal
};
```
:::

每个控制信号都只取决于 opcode，因此可以把它们排成一张以 opcode 为地址的表，表中的每一行就是一条微指令。

## 异常

::: {.并排 left=44%}
![](fig/datapath-8.svg){width=100%}

```c
void step(void) {
  uint32_t inst = imem[pc / 4];
  Ctrl c = rom[BITS(inst, 6, 0)];
  if (!c.valid) { trap(2); return; }
  if (c.sys) {
    uint32_t csr = BITS(inst, 31, 20);
    uint32_t rd = BITS(inst, 11, 7);
    uint32_t rs1 = BITS(inst, 19, 15);
    uint32_t *r = csr == 0x305 ? &mtvec : csr == 0x341 ? &mepc
                : csr == 0x342 ? &mcause : 0;
    if (inst == 0x00000073) trap(11);
    else if (inst == 0x30200073) pc = mepc;
    else if (BITS(inst, 14, 12) == 1 && r) {
      uint32_t old = *r;
      *r = x[rs1];
      if (rd != 0) x[rd] = old;
      pc = pc + 4;
    } else trap(2);
    return;
  }
```
:::

遇到非法指令或 ecall 时，硬件把 PC 存入 mepc，把原因写入 mcause，然后跳到 mtvec；处理程序用 mret 返回。

## 一个时钟周期要多长

<!-- 大纲 时钟周期与多周期微程序 -->

![](fig/timing.svg){width=74%}

单周期处理器的时钟周期由最慢的 lw 决定，大部分电路在大部分时间里闲置。改进的方向有两个，一是多周期处理器，二是下一小节讨论的流水线。

## 多周期处理器与微程序

::: 上下
![](fig/microcode.svg){width=30%}

```c
static const MicroInst store[] = {             // 控制存储器
  // irwrite、abwrite、asrc、bsrc、immsel、alusel、pcwrite、memread、memwrite、wb、next
  [FETCH]   = { 1, 0, A_PC,    B_4,   IMM_I, ADD,   PC_ALU,   0, 0, WB_NONE, DECODE },
  [DECODE]  = { 0, 1, A_OLDPC, B_IMM, IMM_B, ADD,   PC_KEEP,  0, 0, WB_NONE, DISPATCH },
  [R_EX]    = { 0, 0, A_REG,   B_REG, IMM_I, FUNCT, PC_KEEP,  0, 0, WB_NONE, R_WB },
  [R_WB]    = { 0, 0, A_PC,    B_4,   IMM_I, ADD,   PC_KEEP,  0, 0, WB_ALU,  FETCH },
  [ADDI_EX] = { 0, 0, A_REG,   B_IMM, IMM_I, ADD,   PC_KEEP,  0, 0, WB_NONE, R_WB },
  [LW_ADDR] = { 0, 0, A_REG,   B_IMM, IMM_I, ADD,   PC_KEEP,  0, 0, WB_NONE, LW_MEM },
  [LW_MEM]  = { 0, 0, A_PC,    B_4,   IMM_I, ADD,   PC_KEEP,  1, 0, WB_NONE, LW_WB },
  [LW_WB]   = { 0, 0, A_PC,    B_4,   IMM_I, ADD,   PC_KEEP,  0, 0, WB_MDR,  FETCH },
  [SW_ADDR] = { 0, 0, A_REG,   B_IMM, IMM_S, ADD,   PC_KEEP,  0, 0, WB_NONE, SW_MEM },
  [SW_MEM]  = { 0, 0, A_PC,    B_4,   IMM_I, ADD,   PC_KEEP,  0, 1, WB_NONE, FETCH },
  [BEQ]     = { 0, 0, A_PC,    B_4,   IMM_I, ADD,   PC_IF_EQ, 0, 0, WB_NONE, FETCH },
  [JAL]     = { 0, 0, A_OLDPC, B_IMM, IMM_J, ADD,   PC_ALU,   0, 0, WB_PC,   FETCH },
```
:::

一条指令分成若干拍执行，控制器按 μPC 逐条取出微指令，由下一地址字段或分派表决定下一条。
