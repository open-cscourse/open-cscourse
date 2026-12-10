# 计算机组成与单周期处理器

## 这一小节要回答的问题

- 手册说 `add rd, rs1, rs2` 把两个寄存器相加
- 硅片上的电路是怎样做到的？
- 从一台只会数数的机器出发，一步步加部件
- 每一步：一段 C 模拟器 + 一张硬件图，描述同一台机器

## 计算机 = 状态 + 组合逻辑

![](fig/framework.svg){width=80%}

- 组合逻辑读入当前状态，算出下一状态
- 时钟沿到来，所有状态同时改写

## 处理器的状态和规则

- 状态只有三样：PC、32 个寄存器、内存
- 指令集手册 = 状态转移规则
    - `add x3, x1, x2`：x3 ← x1 + x2，PC ← PC + 4
- 造处理器 = 用组合逻辑实现这份规则
- 写模拟器 = 用 `step()` 实现这份规则

```c
for (;;) step();      // 每调用一次，相当于过了一个时钟周期
```

## 第 0 步：只会数数的机器

![](fig/datapath-0.svg){width=22%}

```c
void step(void) {
  pc = pc + 4;
}
```

- 已经有了骨架：「现在在哪」+「下一步去哪」

## 第 1 步：取指

![](fig/datapath-1.svg){width=55%}

- `imem[pc / 4]`：组合读，给地址就出指令
- 指令、数据分两块存储器（哈佛结构）= 真实处理器的 L1i、L1d

## 指令长什么样：R 型

![](fig/format-R.svg){width=95%}

- `opcode`：大类；`rd`、`rs1`、`rs2`：寄存器编号
- `funct3`、`funct7`：区分具体操作（add 与 sub 只差 `funct7`）

## 第 2 步：add

```c
void step(void) {
  uint32_t inst = imem[pc / 4];       // 取指
  uint32_t rd  = BITS(inst, 11, 7);   // 译码：拆出三个寄存器编号
  uint32_t rs1 = BITS(inst, 19, 15);
  uint32_t rs2 = BITS(inst, 24, 20);
  uint32_t a = x[rs1], b = x[rs2];    // 寄存器堆的两个读口
  uint32_t alu = a + b;               // ALU
  if (rd != 0) x[rd] = alu;           // 寄存器堆的写口；x0 恒为 0
  pc = pc + 4;
}
```

- 拆字段在硬件上就是接线

## 第 2 步：add 的数据通路

![](fig/datapath-2.svg){width=100%}

- 寄存器堆：两个组合读口，一个时钟沿写口；`x0` 恒为 0

## 第 3 步：addi 与立即数

![](fig/format-I.svg){width=95%}

- 12 位补码立即数，先符号扩展成 32 位
- ALU 的第二个输入有两个来源 → 选择器 BSel

## 第 3 步：第一个控制信号

```c
  uint32_t imm = SEXT(BITS(inst, 31, 20), 12);   // 立即数生成（I 型）

  int bsel = (op == 0x13);            // 控制信号：addi 让 BSel 选立即数

  uint32_t a = x[rs1];
  uint32_t b = bsel ? imm : x[rs2];   // 选择器 BSel
  uint32_t alu = a + b;
  if (rd != 0) x[rd] = alu;
  pc = pc + 4;
```

## 第 3 步：控制逻辑出现了

![](fig/datapath-3.svg){width=84%}

- 电路分成两半：数据通路 + 控制逻辑

## 第 4 步：lw、sw 与 S 型

![](fig/format-S.svg){width=95%}

- 立即数拆两段：`rs1`、`rs2` 在所有格式里位置不变
- 代价落在立即数生成器上：只是接线 + 选择器 ImmSel

## 第 4 步：五个控制信号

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
```

## 第 4 步：数据存储器与写回

![](fig/datapath-4.svg){width=100%}

## 第 5 步：beq 与 B 型

![](fig/format-B.svg){width=95%}

- 偏移总是偶数，最低位不存
- 位的排列尽量和 S 型对齐，共用接线

## 第 5 步：改变 PC

![](fig/datapath-5.svg){width=82%}

- 比较器判断相等；ALU 算 PC + 偏移（ASel 选 PC）
- PCSel 第一次要看数据：`beq && BrEq`

## 第 6 步：jal 与 J 型

![](fig/format-J.svg){width=95%}

- rd ← PC + 4（返回地址），PC ← PC + 偏移

## 第 6 步：WBSel 多一路

![](fig/datapath-6.svg){width=100%}

## 第 7 步：把控制收进一张表

| 指令 | ImmSel | ASel | BSel | ALUSel | MemRW | RegWEn | WBSel | branch | jump |
|---|---|---|---|---|---|---|---|---|---|
| add、sub | I | 0 | 0 | FUNCT | 0 | 1 | ALU | 0 | 0 |
| addi | I | 0 | 1 | ADD | 0 | 1 | ALU | 0 | 0 |
| lw | I | 0 | 1 | ADD | 0 | 1 | MEM | 0 | 0 |
| sw | S | 0 | 1 | ADD | 1 | 0 | ALU | 0 | 0 |
| beq | B | 1 | 1 | ADD | 0 | 0 | ALU | 1 | 0 |
| jal | J | 1 | 1 | ADD | 0 | 1 | PC+4 | 0 | 1 |

- PCSel = jump 或（branch 且 BrEq）

- 每一行 = 一条微指令；这块 ROM = 控制存储器
- 单周期：每条指令的「微程序」只有一条微指令
- 同一张表化简成门电路 = 硬布线控制

## 第 7 步：完整的单周期处理器

![](fig/datapath-7.svg){width=100%}

## 第 8 步：异常

- 非法指令、`ecall`：停下当前程序，转去处理程序
- 硬件：mepc ← PC，mcause ← 原因，PC ← mtvec
- `mret`：PC ← mepc；`csrrw`：读写 CSR
- 控制表加两列：valid（是否合法）、sys（SYSTEM 指令）
- 异常是操作系统的入口：系统调用、缺页、时钟中断

## 第 8 步：加上 CSR

![](fig/datapath-8.svg){width=100%}

## 一个周期要多长

![](fig/timing.svg){width=85%}

- CPI = 1，但周期由最慢的 lw 决定
- 出路：多周期（下面）、流水线（下一小节）

## 第 9 步：多周期处理器

- 一条指令拆成几步，每步一个短周期
- 部件跨周期复用：一块存储器、一个 ALU
- 加中间寄存器：IR、旧 PC、A、B、ALUOut、MDR
- 控制器自己成了状态机 → 用微程序实现

## 微程序（以 lw 为例）

| 微地址 | 这一拍做什么 | 下一条 |
|---|---|---|
| FETCH | IR ← M\[PC\]；旧 PC ← PC；PC ← PC + 4 | DECODE |
| DECODE | A、B ← 寄存器；ALUOut ← 分支目标 | 按 opcode 分派 |
| LW_ADDR | ALUOut ← A + 立即数 | LW_MEM |
| LW_MEM | MDR ← M\[ALUOut\] | LW_WB |
| LW_WB | R\[rd\] ← MDR | FETCH |

- beq、jal 3 拍；add、addi、sw 4 拍；lw 5 拍

## 微程序控制器

![](fig/microcode.svg){width=80%}

- 1951 年威尔克斯提出；改微码就能改指令集
- 今天的 x86：指令拆成微操作，出厂后还能更新微码

## 自己动手

- 本小节代码：`code/s0.c` 到 `code/s9.c`，`python3 test.py`
- 南大 PA：从 NEMU 模拟器起步
- 一生一芯：从模拟器做到流片
- CS61C Project 3：在 Logisim 里搭数据通路
- Nand2Tetris 第 5 章：十几个芯片拼出一台计算机
