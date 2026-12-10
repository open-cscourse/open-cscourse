# 计算机组成与单周期处理器

## 这一小节要回答的问题

- 手册说 `add rd, rs1, rs2` 把两个寄存器相加
- 硅片上的电路是怎样做到的？
- 只管「跑起来」，先不管快慢

## 处理器是指令集的状态机

![](fig/statemachine.svg){width=60%}

- 状态只有三样：PC、寄存器、内存
- 指令集手册 = 状态转移规则
- 指令也存在内存里（存储程序）

## 先用软件实现一遍

```c
void step(void) {
  uint32_t inst = ld(pc);                 // 取指
  uint32_t op = inst & 0x7f, rd = inst >> 7 & 31,
           rs1 = inst >> 15 & 31, rs2 = inst >> 20 & 31;
  uint32_t next = pc + 4;
  switch (op) {                           // 执行
  case 0x33: x[rd] = x[rs1] + x[rs2];            break; // add
  case 0x03: x[rd] = ld(x[rs1] + immI);          break; // lw
  case 0x23: st(x[rs1] + immS, x[rs2]);          break; // sw
  case 0x63: if (x[rs1] == x[rs2]) next = pc + immB; break; // beq
  }
  pc = next;                              // 更新 PC
}
```

硬件 = 把 `step()` 变成电路，每个周期执行一次

## 代码里的每样东西都对应一个部件

| 代码 | 部件 |
|---|---|
| `pc` | PC 寄存器 |
| `ld(pc)` | 指令存储器 |
| `x[32]` | 寄存器堆（两读一写） |
| `immI` 等 | 立即数生成（基本是接线） |
| `+` `-` / `==` | ALU / 比较器 |
| `ld` `st` | 数据存储器 |
| `switch` `?:` | 多路选择器 |

## 单周期数据通路

![](fig/datapath-none.svg){width=100%}

## 一个周期能走完的关键

- 读是组合逻辑：给地址，结果随后就出来
- 写在时钟沿：PC、寄存器、内存在周期末一起写
- 所有电路每周期都在算，控制信号决定用哪个结果
- 两块存储器 = 真实处理器里的指令缓存和数据缓存

## add x3, x1, x2

![](fig/datapath-add.svg){width=100%}

## lw x3, 8(x1)

![](fig/datapath-lw.svg){width=100%}

## sw x2, 8(x1)

![](fig/datapath-sw.svg){width=100%}

## beq x1, x2, L

![](fig/datapath-beq.svg){width=100%}

## 控制逻辑就是一张表

| 指令 | PCSel | ImmSel | ASel | BSel | ALUSel | MemRW | RegWEn | WBSel |
|---|---|---|---|---|---|---|---|---|
| `add` | +4 | * | Reg | Reg | Add | Read | 1 | ALU |
| `addi` | +4 | I | Reg | Imm | Add | Read | 1 | ALU |
| `lw` | +4 | I | Reg | Imm | Add | Read | 1 | Mem |
| `sw` | +4 | S | Reg | Imm | Add | Write | 0 | * |
| `beq` | 相等? ALU : +4 | B | PC | Imm | Add | Read | 0 | * |
| `jal` | ALU | J | PC | Imm | Add | Read | 1 | PC+4 |

- 纯组合逻辑：门电路实现，或存进 ROM 查表

## 时钟周期由最慢的指令决定

![](fig/timing.svg){width=90%}

- CPI = 1，但周期很长
- 任一时刻大部分电路闲着 → 下一小节：流水线

## 没有展开的内容

- 多周期：一条指令拆成几个周期，部件可复用
- 微程序：把状态机的控制信号存进存储器
- 异常：`mepc`、`mcause`、`mtvec`，PCSel 多一路
- 动手：南大 PA、一生一芯、CS61C Project 3、Nand2Tetris
