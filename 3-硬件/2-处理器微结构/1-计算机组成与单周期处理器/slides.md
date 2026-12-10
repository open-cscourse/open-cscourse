# 计算机组成与单周期处理器

## 计算机 = 状态 + 组合逻辑

![](fig/framework.svg){width=80%}

- 组合逻辑读入当前状态，算出下一状态；时钟沿到来，所有状态同时改写
- 处理器的状态：PC、寄存器、内存；指令集手册 = 状态转移规则

## 第 0 步：只会数数的机器

![](fig/datapath-0.svg){width=28%}

- 一个寄存器 PC，一个加法器：每个时钟沿 PC ← PC + 4
- 已经有了骨架：「现在在哪」+「下一步去哪」

## 第 1 步：取指

![](fig/datapath-1.svg){width=55%}

- 指令存储器是组合读：给地址，指令随后就出来
- 指令、数据分两块存储器（哈佛结构），对应真实处理器的 L1i、L1d

## 第 2 步：add

![](fig/datapath-2.svg){width=80%}

- R 型：opcode、rd、rs1、rs2、funct3、funct7；拆字段就是接线
- 寄存器堆：两个组合读口，一个时钟沿写口；x0 恒为 0

## 第 3 步：addi

![](fig/datapath-3.svg){width=80%}

- I 型：12 位立即数，符号扩展成 32 位
- 选择器 BSel 与第一个控制信号：电路分成数据通路 + 控制逻辑

## 第 4 步：lw、sw

![](fig/datapath-4.svg){width=80%}

- S 型把立即数拆两段，让 rs1、rs2 在所有格式里位置不变
- 数据存储器、写回选择 WBSel；控制信号 RegWEn、MemRW、ImmSel

## 第 5 步：beq

![](fig/datapath-5.svg){width=80%}

- 比较器判断相等；ALU 算 PC + 偏移（ASel 选 PC）
- PCSel 第一次要看数据：beq 且 BrEq 才跳

## 第 6 步：jal

![](fig/datapath-6.svg){width=80%}

- J 型：rd ← PC + 4（返回地址），PC ← PC + 偏移
- WBSel 多一路 PC+4；其余 RV32I 指令都是这几条路的变体

## 第 7 步：控制存储器

![](fig/datapath-7.svg){width=80%}

- 每个控制信号都是 opcode 的函数 → 一张表，存进以 opcode 为地址的 ROM
- 表的一行 = 一条微指令；单周期 = 每条指令的微程序只有一条微指令

## 第 8 步：异常

![](fig/datapath-8.svg){width=82%}

- 非法指令、ecall：mepc ← PC，mcause ← 原因，PC ← mtvec；mret：PC ← mepc
- 异常是操作系统的入口：系统调用、缺页、时钟中断

## 一个周期要多长

![](fig/timing.svg){width=80%}

- CPI = 1，但周期由最慢的 lw 决定，大部分电路大部分时间闲着
- 出路：多周期（第 9 步）、流水线（下一小节）

## 第 9 步：多周期与微程序

![](fig/microcode.svg){width=62%}

- 一条指令拆成几拍，一块存储器、一个 ALU 跨拍复用；beq 3 拍，add 4 拍，lw 5 拍
- 控制器成了状态机：μPC 取微指令，下一地址字段或分派表决定下一条
