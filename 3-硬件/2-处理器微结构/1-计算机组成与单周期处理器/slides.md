# 计算机组成与单周期处理器

## 计算机由状态和组合逻辑构成

![](fig/framework.svg){width=78%}

- 组合逻辑读入当前状态并算出下一状态，时钟沿到来时所有状态同时被改写。
- 处理器的状态由 PC、寄存器和内存组成，指令集手册规定了状态如何转移。

## 第 0 步　只会数数的机器

![](fig/datapath-0.svg){width=26%}

```c
void step(void) {
  pc = pc + 4;
}
```

- 寄存器 PC 和一个加法器构成最简单的状态机，每个时钟沿 PC 增加 4。

## 第 1 步　取指

![](fig/datapath-1.svg){width=34%}

```c
void step(void) {
  uint32_t inst = imem[pc / 4];       // 取出指令，但暂时还没有部件使用它
  (void)inst;
  pc = pc + 4;
}
```

- 指令存储器的读是组合的，地址送入之后指令随即出现在输出端。

## 第 2 步　add

![](fig/datapath-2.svg){width=82%}

- R 型指令的各个字段位置固定，拆出寄存器编号在硬件上只是接线。
- 寄存器堆有两个组合读口和一个在时钟沿写入的写口，对 x0 的写入被忽略。

## 第 2 步的模拟器

```c
void step(void) {
  uint32_t inst = imem[pc / 4];       // 取指
  uint32_t rd  = BITS(inst, 11, 7);   // 译码，拆出三个寄存器编号
  uint32_t rs1 = BITS(inst, 19, 15);
  uint32_t rs2 = BITS(inst, 24, 20);
  uint32_t a = x[rs1], b = x[rs2];    // 寄存器堆的两个读口
  uint32_t alu = a + b;               // ALU
  if (rd != 0) x[rd] = alu;           // 寄存器堆的写口；x0 恒为 0
  pc = pc + 4;
}
```

## 第 3 步　addi

![](fig/datapath-3.svg){width=82%}

- I 型指令携带 12 位立即数，使用前要符号扩展成 32 位。
- 选择器 BSel 由第一个控制信号驱动，电路从此分为数据通路和控制逻辑。

## 第 3 步的模拟器

```c
void step(void) {
  uint32_t inst = imem[pc / 4];
  uint32_t op  = BITS(inst, 6, 0);    // 操作码 0x33 表示 add，0x13 表示 addi
  uint32_t rd  = BITS(inst, 11, 7);
  uint32_t rs1 = BITS(inst, 19, 15);
  uint32_t rs2 = BITS(inst, 24, 20);
  uint32_t imm = SEXT(BITS(inst, 31, 20), 12);   // 立即数生成（I 型）

  int bsel = (op == 0x13);            // 控制信号 BSel，执行 addi 时选立即数

  uint32_t a = x[rs1];
  uint32_t b = bsel ? imm : x[rs2];   // 选择器 BSel
  uint32_t alu = a + b;
  if (rd != 0) x[rd] = alu;
  pc = pc + 4;
}
```

## 第 4 步　lw 与 sw

![](fig/datapath-4.svg){width=82%}

- S 型指令把立即数拆成两段，使 rs1 和 rs2 在所有格式中位置不变。
- 访存需要数据存储器和写回选择器，控制信号增加到五个。

## 第 4 步的模拟器

```c
  // 控制信号
  int immsel = (op == 0x23);          // 0 选 I 型立即数，1 选 S 型
  int bsel   = (op != 0x33);          // 只有 add 用第二个寄存器
  int memrw  = (op == 0x23);          // 1 表示写数据存储器
  int wbsel  = (op == 0x03);          // 0 写回 ALU 结果，1 写回读出的数据
  int regwen = (op != 0x23);          // sw 不写寄存器

  // 数据通路
  uint32_t imm = immsel ? immS : immI;
  uint32_t a = x[rs1];
  uint32_t b = bsel ? imm : x[rs2];
  uint32_t alu = a + b;               // 对 lw、sw 来说，这就是访存地址
  uint32_t rdata = DMEM(alu);         // 读口总在读，用不用由 WBSel 决定
  if (memrw) DMEM(alu) = x[rs2];
  uint32_t wb = wbsel ? rdata : alu;
  if (regwen && rd != 0) x[rd] = wb;
  pc = pc + 4;
```

## 第 5 步　beq

![](fig/datapath-5.svg){width=82%}

- 比较器判断两个寄存器是否相等，ALU 在 ASel 选中 PC 时计算跳转目标。
- 只有当指令是 beq 且比较结果相等时，PCSel 才选择跳转目标。

## 第 5 步的模拟器

```c
  // 控制信号
  int immsel = op == 0x23 ? 1 : op == 0x63 ? 2 : 0;   // I / S / B
  int asel   = (op == 0x63);          // 1 让 ALU 的 A 输入选 PC
  int bsel   = (op != 0x33);
  int memrw  = (op == 0x23);
  int wbsel  = (op == 0x03);
  int regwen = (op != 0x23 && op != 0x63);
  int pcsel  = (op == 0x63 && breq);  // 1 让 PC 取 ALU 算出的跳转目标

  // 数据通路
  uint32_t imm = immsel == 0 ? immI : immsel == 1 ? immS : immB;
  uint32_t a = asel ? pc : x[rs1];
  uint32_t b = bsel ? imm : x[rs2];
  uint32_t alu = a + b;
  uint32_t rdata = DMEM(alu);
  if (memrw) DMEM(alu) = x[rs2];
  uint32_t wb = wbsel ? rdata : alu;
  if (regwen && rd != 0) x[rd] = wb;
  pc = pcsel ? alu : pc + 4;
```

## 第 6 步　jal

![](fig/datapath-6.svg){width=82%}

- jal 把返回地址 PC + 4 写入 rd，并跳转到 PC 加偏移处。
- 写回选择器因此增加 PC + 4 这一路输入。

## 第 6 步的模拟器

```c
  // 控制信号
  int immsel = op == 0x23 ? 1 : op == 0x63 ? 2 : op == 0x6f ? 3 : 0;  // I/S/B/J
  int asel   = (op == 0x63 || op == 0x6f);
  int bsel   = (op != 0x33);
  int memrw  = (op == 0x23);
  int wbsel  = op == 0x03 ? 1 : op == 0x6f ? 2 : 0;  // ALU / 读出数据 / PC+4
  int regwen = (op != 0x23 && op != 0x63);
  int pcsel  = (op == 0x63 && breq) || op == 0x6f;

  // 数据通路
  uint32_t imm = immsel == 0 ? immI : immsel == 1 ? immS : immsel == 2 ? immB : immJ;
  uint32_t a = asel ? pc : x[rs1];
  uint32_t b = bsel ? imm : x[rs2];
  uint32_t alu = a + b;
  uint32_t rdata = DMEM(alu);
  if (memrw) DMEM(alu) = x[rs2];
  uint32_t wb = wbsel == 0 ? alu : wbsel == 1 ? rdata : pc + 4;
  if (regwen && rd != 0) x[rd] = wb;
  pc = pcsel ? alu : pc + 4;
```

## 第 7 步　控制存储器

![](fig/datapath-7.svg){width=74%}

- 每个控制信号都只取决于 opcode，因此可以把它们排成表，存入以 opcode 为地址的 ROM。
- 表中的一行称为一条微指令，单周期处理器的每条指令只对应一条微指令。

## 第 7 步的控制存储器

```c
typedef struct {                           // 一条微指令就是一组控制信号
  unsigned immsel : 2, asel : 1, bsel : 1, alusel : 1,
           memrw : 1, regwen : 1, wbsel : 2, branch : 1, jump : 1;
} Ctrl;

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

## 第 8 步　异常

![](fig/datapath-8.svg){width=78%}

- 遇到非法指令或 ecall 时，硬件把 PC 存入 mepc，把原因写入 mcause，然后跳到 mtvec。
- 处理程序执行 mret 返回 mepc 所指的位置。

## 第 8 步的模拟器

```c
void step(void) {
  uint32_t inst = imem[pc / 4];
  Ctrl c = rom[BITS(inst, 6, 0)];          // 查控制存储器
  if (!c.valid) { trap(2); return; }       // 非法指令不改变任何其他状态
  if (c.sys) {                             // SYSTEM 类指令再按其余字段细分
    uint32_t csr = BITS(inst, 31, 20);
    uint32_t rd = BITS(inst, 11, 7), rs1 = BITS(inst, 19, 15);
    uint32_t *r = csr == 0x305 ? &mtvec : csr == 0x341 ? &mepc
                : csr == 0x342 ? &mcause : 0;  // csrrw 要读写的 CSR
    if (inst == 0x00000073) trap(11);                  // ecall
    else if (inst == 0x30200073) pc = mepc;            // mret 返回 mepc
    else if (BITS(inst, 14, 12) == 1 && r) {           // csrrw 交换 CSR 与寄存器
      uint32_t old = *r;
      *r = x[rs1];
      if (rd != 0) x[rd] = old;
      pc = pc + 4;
    } else trap(2);
    return;
  }
```

## 一个周期要多长

![](fig/timing.svg){width=80%}

- 每条指令只用一个周期，但周期长度由最慢的 lw 决定，大部分电路在大部分时间里闲置。
- 改进的方向有两个，一是多周期处理器，二是下一小节讨论的流水线。

## 第 9 步　多周期与微程序

![](fig/microcode.svg){width=60%}

- 一条指令分成若干拍执行，存储器和 ALU 在不同的拍里被重复使用。
- 控制器按 μPC 逐条取出微指令，由下一地址字段或分派表决定下一条。

## 第 9 步的控制存储器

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
};

static const uint8_t dispatch[128] = {         // 分派表，由操作码查出该指令的第一条微指令
  [0x33] = R_EX, [0x13] = ADDI_EX, [0x03] = LW_ADDR,
  [0x23] = SW_ADDR, [0x63] = BEQ, [0x6f] = JAL,
};
```
