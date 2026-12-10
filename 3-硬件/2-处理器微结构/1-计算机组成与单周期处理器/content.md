# 计算机组成与单周期处理器

指令集手册写着 `add rd, rs1, rs2` 把两个寄存器相加。硅片上的电路是怎样做到这件事的？本小节从一台只会数数的机器出发，一步一步加部件，最后得到一台能执行加减、访存、分支、函数调用，还能处理异常的 RISC-V 处理器；再把它改造成多周期、微程序控制的版本。每一步都同时给出两样东西：一段 C 写的模拟器，和对应的硬件数据通路图。两者描述的是同一台机器。

这里不讲效率，怎样让机器跑得快是本节后面几个小节的事。门电路、多路选择器、触发器的原理见“数字逻辑”一节；指令集的整体设计见“指令集基础与 RISC-V”小节。

## 计算机由状态和组合逻辑构成

任何数字系统都可以拆成两部分。一部分是状态，由寄存器、存储器这类有记忆的时序电路保存；另一部分是组合逻辑，没有记忆，输出只取决于此刻的输入。组合逻辑读入当前的状态，算出下一个状态；时钟的每个上升沿，所有状态同时被改写成算好的新值。然后组合逻辑又基于新状态开始计算，如此循环。

![计算机由状态和组合逻辑构成。组合逻辑读入当前状态，算出下一状态，时钟沿到来时状态被改写。](fig/framework.svg){width=88%}

处理器也是这样一台机器。从程序员的角度看，RISC-V 处理器的状态只有三样：程序计数器 PC、32 个通用寄存器、内存。指令集手册其实是一份状态转移规则，它规定了在任意状态下执行 PC 所指的那条指令之后，下一个状态是什么。比如 `add x3, x1, x2` 的规则是“x3 变成 x1 + x2，PC 加 4，其余不变”。指令本身也存放在内存里，和数据一样是一串比特，这就是冯·诺依曼的“存储程序”。

所以，造一台处理器，就是用组合逻辑实现这份规则。写一个模拟器也是同一件事：用全局变量表示状态，写一个函数 `step()` 按规则把状态改写一次，然后反复调用它。

```c
for (;;) step();      // 每调用一次，相当于过了一个时钟周期
```

下面就从最简单的 `step()` 开始。本小节的全部代码都在 `code/` 目录下，每一步是一个能编译运行的文件（`s0.c` 到 `s9.c`），`test.py` 用手工编码的 RISC-V 机器码对它们逐一做了测试。

## 第 0 步　只会数数的机器

最简单的状态机只有一个状态 PC，规则只有一条：每个周期加 4。

```c
void step(void) {
  pc = pc + 4;
}
```

对应的硬件是一个 32 位寄存器加一个加法器。加法器的输出接回寄存器的输入，每个时钟沿 PC 就变成 PC+4。

![第 0 步的数据通路只包含 PC 和一个加 4 的加法器。本小节的数据通路图中，灰底的部件是状态元件，蓝色的部件和连线是这一步新加入的。](fig/datapath-0.svg){width=36%}

这台机器什么有用的事也不做，但它已经具备了处理器的骨架，即一个记录当前执行位置的状态，以及一块计算下一个执行位置的组合逻辑。

## 第 1 步　取指

下一步是按 PC 从指令存储器里把指令取出来。

```c
void step(void) {
  uint32_t inst = imem[pc / 4];       // 取出指令，但暂时还没有部件使用它
  (void)inst;
  pc = pc + 4;
}
```

模拟器里的 `imem` 是一个 `uint32_t` 数组，每个元素是一条 32 位的指令，所以字节地址 PC 要除以 4 才是数组下标。硬件上，指令存储器的读是组合的：地址送进去，指令随后就出现在输出端，不需要等时钟。

![第 1 步在数据通路中加入了指令存储器 IMEM。](fig/datapath-1.svg){width=48%}

这里把指令和数据分开放在两块存储器里（第 4 步会加入数据存储器），这样取指和读写数据可以在同一个周期里进行，这种组织叫哈佛结构。真实处理器只有一个主存，但一级缓存分成了指令缓存和数据缓存，所以这两块存储器对应的其实是两块一级缓存（见“存储层次”一节）。

## 第 2 步　add，第一条真正的指令

要执行指令，先得看懂指令。RISC-V 的每条指令都是 32 位，按固定的位置划分成若干字段。`add` 属于 R 型（register，三个操作数都是寄存器）：

![R 型指令格式与 add x3, x1, x2 的编码。](fig/format-R.svg){width=88%}

指令的最低 7 位（第 6 到 0 位）是操作码 `opcode`，它表示指令所属的大类，所有 R 型运算指令的操作码都是 `0x33`。第 11 到 7 位是目的寄存器的编号 `rd`，5 位恰好能表示 0 到 31 这 32 个寄存器。`rs1` 和 `rs2` 是两个源寄存器的编号。`funct3` 和 `funct7` 在同一个大类之内进一步区分具体的操作，例如 `add` 和 `sub` 的编码只在 `funct7` 上不同。

模拟器用两个宏从指令里取字段：

```c
// 取出 x 的第 hi 位到第 lo 位（含两端），右对齐。
#define BITS(x, hi, lo) (((x) >> (lo)) & ((1u << ((hi) - (lo) + 1)) - 1))
// 把 n 位的补码数符号扩展成 32 位。
#define SEXT(x, n)      ((int32_t)((uint32_t)(x) << (32 - (n))) >> (32 - (n)))
```

于是 `BITS(inst, 11, 7)` 就是 `rd`。有了这些，就能执行 `add`：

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

硬件上要加两样东西。一是寄存器堆（register file），它由 32 个寄存器组成，有两个读口和一个写口。读口是组合的，给出编号 `rs1`、`rs2`，两个寄存器的值随后出现在输出端；写口在时钟沿把数据写进编号为 `rd` 的寄存器。二是 ALU，这里只需要它做加法。拆字段在硬件上不需要任何逻辑，只是把指令的某几根线接到寄存器堆的编号输入上。

![第 2 步加入了寄存器堆和 ALU，ALU 的结果接回寄存器堆的写口。](fig/datapath-2.svg){width=90%}

`x0` 在 RISC-V 里恒为 0，所以写口要忽略对 `x0` 的写入，代码里的 `if (rd != 0)` 就是这个意思。这台机器不管拿到什么指令都当成 `add` 执行，因为它还没有能力区分指令。

## 第 3 步　addi，立即数与第一个选择器

`addi x4, x3, -13` 的第二个操作数不在寄存器里，而是直接写在指令中，叫作立即数（immediate）。它属于 I 型格式：

![I 型指令格式与 addi x4, x3, -13 的编码。](fig/format-I.svg){width=88%}

12 位的立即数是补码，要先符号扩展成 32 位才能参与运算：把最高位（第 11 位）复制到更高的 20 位上。−13 的 12 位补码是 `111111110011`，扩展后仍然是 −13。

现在 ALU 的第二个输入有两个来源：`add` 用寄存器 `rs2` 的值，`addi` 用立即数。硬件上用一个多路选择器 BSel 来选；选哪一路，要看指令的 `opcode`。这就是第一个控制信号：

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

![第 3 步加入了立即数生成器 ImmGen 和选择器 BSel，控制逻辑也从这一步开始出现。](fig/datapath-3.svg){width=90%}

从这一步开始，电路分成了两部分，一部分是数据流经的数据通路（datapath），另一部分是根据指令产生选择信号的控制逻辑（control）。注意 `addi` 的第 24 到 20 位是立即数的一部分，寄存器堆照样会把它当成 `rs2` 读出一个值，只是 BSel 不选它而已。硬件里所有部件每个周期都在工作，控制信号只决定采用哪个结果。

## 第 4 步　lw 和 sw，访问内存

`lw x3, 8(x1)` 从地址 x1 + 8 读一个字到 x3；`sw x1, -8(x2)` 把 x1 写到地址 x2 − 8。`lw` 用的是 I 型格式，`sw` 用的是 S 型：

![S 型指令格式与 sw x1, -8(x2) 的编码。](fig/format-S.svg){width=88%}

S 型没有 `rd`，原来 `rd` 所在的第 11 到 7 位放了立即数的低 5 位。为什么要把立即数拆成两段？因为这样 `rs1`、`rs2` 在所有格式里都处在同样的位置，寄存器堆的编号输入可以直接接线，不需要先判断指令格式。代价落在立即数生成器上，它要根据格式从不同的位置拼出立即数，但拼接本身只是接线，再加一个选择器 ImmSel。

访存要加一块数据存储器 DMEM。地址由 ALU 算出（基址加偏移）。读出的数据和 ALU 的结果都可能写回寄存器，于是写回端又多一个选择器 WBSel。`sw` 不写寄存器，所以寄存器堆的写口需要一个使能信号 RegWEn；数据存储器需要一个读写信号 MemRW。

```c
void step(void) {
  uint32_t inst = imem[pc / 4];
  uint32_t op  = BITS(inst, 6, 0);    // 0x33 add  0x13 addi  0x03 lw  0x23 sw
  uint32_t rd  = BITS(inst, 11, 7);
  uint32_t rs1 = BITS(inst, 19, 15);
  uint32_t rs2 = BITS(inst, 24, 20);
  uint32_t immI = SEXT(BITS(inst, 31, 20), 12);
  uint32_t immS = SEXT(BITS(inst, 31, 25) << 5 | BITS(inst, 11, 7), 12);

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
}
```

![第 4 步加入了数据存储器 DMEM 和写回选择器 WBSel。](fig/datapath-4.svg){width=90%}

控制信号已经有 5 个，每一个都是 `opcode` 的函数。数据存储器的读口和寄存器堆一样关不掉：每条指令都会用 ALU 的结果当地址读一次，只是除了 `lw` 以外没有人用读出的值。

## 第 5 步　beq，改变 PC

到目前为止，PC 只会加 4。`beq x2, x0, 8` 在 x2 等于 x0 时跳到 PC + 8，否则照常执行下一条。它是 B 型格式：

![B 型指令格式与 beq x2, x0, 8 的编码。](fig/format-B.svg){width=88%}

跳转偏移总是 2 的倍数，所以最低位不存，13 位的偏移 `imm[12:1]` 放进指令。位的排列看起来很乱，其实是为了和 S 型尽量对齐：`imm[10:5]` 和 `imm[4:1]` 的位置与 S 型相同，立即数生成器能共用大部分接线。

执行 `beq` 要算两件事：两个寄存器是否相等，以及跳转目标 PC + 偏移。前者加一个比较器；后者让 ALU 来算，于是 ALU 的第一个输入也需要一个选择器 ASel，在寄存器和 PC 之间选。PC 的输入端也变成了一个选择器 PCSel，在 PC+4 和 ALU 算出的目标之间选。

```c
void step(void) {
  uint32_t inst = imem[pc / 4];
  uint32_t op  = BITS(inst, 6, 0);    // 新增 0x63 beq
  uint32_t rd  = BITS(inst, 11, 7);
  uint32_t rs1 = BITS(inst, 19, 15);
  uint32_t rs2 = BITS(inst, 24, 20);
  uint32_t immI = SEXT(BITS(inst, 31, 20), 12);
  uint32_t immS = SEXT(BITS(inst, 31, 25) << 5 | BITS(inst, 11, 7), 12);
  uint32_t immB = SEXT(BITS(inst, 31, 31) << 12 | BITS(inst, 7, 7) << 11 |
                       BITS(inst, 30, 25) << 5  | BITS(inst, 11, 8) << 1, 13);
  int breq = (x[rs1] == x[rs2]);      // 比较器

  // 控制信号
  int immsel = op == 0x23 ? 1 : op == 0x63 ? 2 : 0;   // I / S / B
  int asel   = (op == 0x63);          // 1 让 ALU 的 A 输入选 PC
  int bsel   = (op != 0x33);
  int memrw  = (op == 0x23);
  int wbsel  = (op == 0x03);
  int regwen = (op != 0x23 && op != 0x63);
  int pcsel  = (op == 0x63 && breq);  // 1 让 PC 取 ALU 算出的跳转目标

  // 数据通路
  uint32_t imms[] = { immI, immS, immB };   // 三选一的选择器 ImmSel
  uint32_t imm = imms[immsel];
  uint32_t a = asel ? pc : x[rs1];
  uint32_t b = bsel ? imm : x[rs2];
  uint32_t alu = a + b;
  uint32_t rdata = DMEM(alu);
  if (memrw) DMEM(alu) = x[rs2];
  uint32_t wb = wbsel ? rdata : alu;
  if (regwen && rd != 0) x[rd] = wb;
  pc = pcsel ? alu : pc + 4;
}
```

![第 5 步加入了比较器以及选择器 ASel 和 PCSel。](fig/datapath-5.svg){width=90%}

PCSel 是第一个不只取决于 `opcode` 的控制信号，它的取值还依赖比较器的输出 BrEq。有了条件分支，这台机器已经能写循环了。`test.py` 里用它算出了 10 + 9 + … + 1 = 55。

## 第 6 步　jal，函数调用

`jal x1, 12` 跳到 PC + 12，同时把返回地址 PC + 4 存进 x1。它是 J 型格式：

![J 型指令格式与 jal x1, 12 的编码。](fig/format-J.svg){width=88%}

跳转目标照样由 ALU 用 PC 加立即数算出。新的只有一件事：写回寄存器的值是 PC + 4，所以 WBSel 加第三路输入。

```c
void step(void) {
  uint32_t inst = imem[pc / 4];
  uint32_t op  = BITS(inst, 6, 0);    // 新增 0x6f jal
  uint32_t rd  = BITS(inst, 11, 7);
  uint32_t rs1 = BITS(inst, 19, 15);
  uint32_t rs2 = BITS(inst, 24, 20);
  uint32_t immI = SEXT(BITS(inst, 31, 20), 12);
  uint32_t immS = SEXT(BITS(inst, 31, 25) << 5 | BITS(inst, 11, 7), 12);
  uint32_t immB = SEXT(BITS(inst, 31, 31) << 12 | BITS(inst, 7, 7) << 11 |
                       BITS(inst, 30, 25) << 5  | BITS(inst, 11, 8) << 1, 13);
  uint32_t immJ = SEXT(BITS(inst, 31, 31) << 20 | BITS(inst, 19, 12) << 12 |
                       BITS(inst, 20, 20) << 11 | BITS(inst, 30, 21) << 1, 21);
  int breq = (x[rs1] == x[rs2]);

  // 控制信号
  int immsel = op == 0x23 ? 1 : op == 0x63 ? 2     // I/S/B/J
             : op == 0x6f ? 3 : 0;
  int asel   = (op == 0x63 || op == 0x6f);
  int bsel   = (op != 0x33);
  int memrw  = (op == 0x23);
  int wbsel  = op == 0x03 ? 1 : op == 0x6f ? 2 : 0;  // ALU / 读出数据 / PC+4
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
  uint32_t wbs[] = { alu, rdata, pc + 4 };   // 三选一的选择器 WBSel
  uint32_t wb = wbs[wbsel];
  if (regwen && rd != 0) x[rd] = wb;
  pc = pcsel ? alu : pc + 4;
}
```

![第 6 步为写回选择器 WBSel 增加了 PC+4 这一路输入。](fig/datapath-6.svg){width=90%}

RV32I 的其余指令都是这几条路的变体，这里不再逐条加入：`jalr` 用寄存器加立即数作为目标；`lui` 和 `auipc` 是 U 型，分别让 ALU 直接放过立即数、或者算 PC 加立即数；其余的分支、运算和访存只是比较器、ALU、存储器多支持几种操作。

## 第 7 步　把控制收进一张表

回头看第 6 步的代码，控制信号散落在一串 `?:` 和 `==` 里，每加一条指令都要改好几处。但仔细看，除了 PCSel 还要看 BrEq，其余每个信号都只是 `opcode` 的函数。既然如此，不如把每条指令需要的信号排成一张表，存进一块只读存储器（ROM），用 `opcode` 当地址去查：

```c
#include "machine.h"

enum { IMM_I, IMM_S, IMM_B, IMM_J };       // ImmSel
enum { WB_ALU, WB_MEM, WB_PC4 };           // WBSel
enum { ALU_ADD, ALU_FUNCT };               // ALUSel 选择固定做加法，或由 funct7 决定加减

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

void step(void) {
  uint32_t inst = imem[pc / 4];
  Ctrl c = rom[BITS(inst, 6, 0)];          // 查控制存储器

  // 以下全是数据通路，只按 c 里的控制信号做选择
  uint32_t rd  = BITS(inst, 11, 7);
  uint32_t rs1 = BITS(inst, 19, 15);
  uint32_t rs2 = BITS(inst, 24, 20);
  uint32_t imm =
    c.immsel == IMM_I ? SEXT(BITS(inst, 31, 20), 12) :
    c.immsel == IMM_S ? SEXT(BITS(inst, 31, 25) << 5 | BITS(inst, 11, 7), 12) :
    c.immsel == IMM_B ? SEXT(BITS(inst, 31, 31) << 12 | BITS(inst, 7, 7) << 11 |
                             BITS(inst, 30, 25) << 5  | BITS(inst, 11, 8) << 1, 13) :
                        SEXT(BITS(inst, 31, 31) << 20 | BITS(inst, 19, 12) << 12 |
                             BITS(inst, 20, 20) << 11 | BITS(inst, 30, 21) << 1, 21);
  int breq = (x[rs1] == x[rs2]);
  uint32_t a = c.asel ? pc : x[rs1];
  uint32_t b = c.bsel ? imm : x[rs2];
  int sub = (c.alusel == ALU_FUNCT && BITS(inst, 30, 30));   // sub 的 funct7 是 0x20
  uint32_t alu = sub ? a - b : a + b;
  uint32_t rdata = DMEM(alu);
  if (c.memrw) DMEM(alu) = x[rs2];
  uint32_t wb = c.wbsel == WB_ALU ? alu : c.wbsel == WB_MEM ? rdata : pc + 4;
  if (c.regwen && rd != 0) x[rd] = wb;
  pc = (c.jump || (c.branch && breq)) ? alu : pc + 4;
}
```

`add` 和 `sub` 的 `opcode` 相同，靠 `funct7` 的第 30 位区分。表里只写“由 funct 决定”（`ALU_FUNCT`），再由一小块逻辑看第 30 位。真实设计里也常常这样分两级译码。

![第 7 步把控制逻辑换成了一块以 opcode 为地址的控制存储器。](fig/datapath-7.svg){width=90%}

现在整台处理器清楚地分成两半，数据通路只按照控制信号做选择，控制存储器只负责把指令翻译成一组控制信号。表里的一行（一组控制信号）叫作一条微指令（microinstruction），存放它们的 ROM 叫作控制存储器（control store），用这种方式实现控制器叫作微程序控制。在单周期处理器里，每条指令的“微程序”只有一条微指令。第 9 步会看到一条指令执行好几条微指令的情形。

同一张表也可以化简成门电路，这就是硬布线控制。两种实现的功能完全相同，区别在于 ROM 便于修改，而门电路面积更小、速度更快。

::: 要点
单周期处理器由数据通路和一张控制表组成。数据通路由“数字逻辑”里学过的寄存器、加法器、选择器搭成，控制表把每条指令翻译成一组选择信号。整台机器里没有任何新东西。
:::

## 第 8 步　异常

如果取到的指令不在表里，第 7 步的处理器会怎样？查表得到全 0 的控制信号，它什么也不写，PC 加 4，悄悄跳了过去。真实的处理器不能这样：遇到非法指令、或者程序主动请求操作系统服务（`ecall`），处理器要停下当前的程序，转去执行一段处理程序，处理完再回来。这就是异常（exception）。

为此要增加几个控制状态寄存器（CSR）。`mtvec` 保存异常处理程序的入口地址，由操作系统事先设置；`mepc` 保存发生异常的那条指令的地址，处理程序结束后从这里返回；`mcause` 记录异常的原因，例如 2 表示非法指令，11 表示 `ecall`。

进入异常时，硬件把 PC 存进 `mepc`、把原因写进 `mcause`，然后把 PC 设成 `mtvec`；这条指令本身不改变任何其他状态。处理程序执行 `mret`，PC 回到 `mepc`。CSR 用 `csrrw` 指令读写，它把一个 CSR 和一个通用寄存器的值交换。控制表加两列：`valid` 标记合法指令，`sys` 标记 `ecall`、`mret`、`csrrw` 这类 SYSTEM 指令（它们共用 `opcode` `0x73`，再按其余字段细分）：

```c
typedef struct {                           // 一条微指令就是一组控制信号
  unsigned valid : 1, sys : 1,             // 新增两列，标记合法指令和 SYSTEM 类指令
           immsel : 2, asel : 1, bsel : 1, alusel : 1,
           memrw : 1, regwen : 1, wbsel : 2, branch : 1, jump : 1;
} Ctrl;

static const Ctrl rom[128] = {             // 控制存储器，以 7 位操作码为地址
  //        valid、sys、immsel、asel、bsel、alusel、memrw、regwen、wbsel、branch、jump
  [0x33] = { 1, 0, IMM_I, 0, 0, ALU_FUNCT, 0, 1, WB_ALU, 0, 0 },  // add, sub
  [0x13] = { 1, 0, IMM_I, 0, 1, ALU_ADD,   0, 1, WB_ALU, 0, 0 },  // addi
  [0x03] = { 1, 0, IMM_I, 0, 1, ALU_ADD,   0, 1, WB_MEM, 0, 0 },  // lw
  [0x23] = { 1, 0, IMM_S, 0, 1, ALU_ADD,   1, 0, WB_ALU, 0, 0 },  // sw
  [0x63] = { 1, 0, IMM_B, 1, 1, ALU_ADD,   0, 0, WB_ALU, 1, 0 },  // beq
  [0x6f] = { 1, 0, IMM_J, 1, 1, ALU_ADD,   0, 1, WB_PC4, 0, 1 },  // jal
  [0x73] = { 1, 1, IMM_I, 0, 0, ALU_ADD,   0, 0, WB_ALU, 0, 0 },  // ecall, mret, csrrw
};
```

```c
uint32_t mepc, mcause, mtvec;              // 控制状态寄存器（CSR）

static void trap(uint32_t cause) {         // 进入异常时记下现场，跳到处理程序
  mepc = pc;
  mcause = cause;
  pc = mtvec;
}

void step(void) {
  uint32_t inst = imem[pc / 4];
  Ctrl c = rom[BITS(inst, 6, 0)];          // 查控制存储器
  if (!c.valid) { trap(2); return; }       // 非法指令不改变任何其他状态
  if (c.sys) {                             // SYSTEM 类指令再按其余字段细分
    uint32_t csr = BITS(inst, 31, 20);
    uint32_t rd = BITS(inst, 11, 7);
    uint32_t rs1 = BITS(inst, 19, 15);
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

`step()` 的其余部分与第 7 步相同。

![第 8 步加入了控制状态寄存器 CSR，PCSel 因此多出 mtvec 和 mepc 两路输入。图中没有画出 csrrw 对 CSR 的读写和 mcause 的写入。](fig/datapath-8.svg){width=96%}

系统调用、缺页和时钟中断都经由这条路径进入操作系统，因此异常机制是操作系统的入口（见“操作系统”一节）。在流水线处理器里，异常发生时前后几条指令处在不同的阶段，怎样做到“前面的都完成、后面的都没生效”，见“流水线”小节。

## 一个周期要多长

单周期处理器的时钟周期，必须长到让最慢的指令也能走完。按教学中常用的典型延迟，`lw` 要依次经过取指、读寄存器、ALU、访存、写回，共 800 ps；`add` 不访存，只要 600 ps，但也只能按 800 ps 一个周期执行：

![不同指令走完一遍的时间。时钟周期由最慢的 lw 决定。](fig/timing.svg){width=80%}

每条指令一个周期（CPI = 1），但周期很长，而且任一时刻大部分电路都闲着：信号还在 ALU 里走的时候，指令存储器早就算完了。有两条出路：一是把一条指令拆成几个短周期，各指令按需要用不同的周期数，这就是下面的多周期处理器；二是让各部件同时为不同的指令工作，这就是下一小节的流水线。

## 第 9 步　多周期处理器与微程序

多周期处理器把一条指令拆成几步，每步一个时钟周期，周期长度由最慢的一步决定，大约是单周期的四分之一。既然每步在不同的周期里，同一个部件就可以在不同的周期里重复使用：整台机器只要一块存储器（取指和读写数据轮流用），一个 ALU（既算 PC+4，又算地址，又做运算）。代价是要加一些程序员看不见的寄存器，把上一步的结果保存到下一步：指令寄存器 IR、旧 PC、两个操作数寄存器 A 和 B、ALU 结果寄存器 ALUOut、存储器数据寄存器 MDR。

控制器现在要记住“这条指令做到第几步了”，它本身成了一个状态机。用微程序实现这个状态机最为自然，每一步对应一条存放在控制存储器里的微指令；一个微程序计数器 μPC 指向当前微指令；每条微指令里除了控制位，还有一个“下一地址”字段。

![微程序控制器在每个周期按 μPC 取出一条微指令，微指令的控制位驱动数据通路，下一地址字段决定下一条微指令。](fig/microcode.svg){width=80%}

我们这台机器的微程序如下（ALUOut 每个周期都锁存 ALU 的结果）：

| 微地址 | 这一拍做什么 | 下一条 |
|---|---|---|
| FETCH | IR ← M\[PC\]；旧 PC ← PC；PC ← PC + 4 | DECODE |
| DECODE | A ← R\[rs1\]；B ← R\[rs2\]；ALUOut ← 旧 PC + B 型立即数（先算好分支目标） | 按 opcode 分派 |
| R_EX | ALUOut ← A ± B | R_WB |
| ADDI_EX | ALUOut ← A + I 型立即数 | R_WB |
| R_WB | R\[rd\] ← ALUOut | FETCH |
| LW_ADDR | ALUOut ← A + I 型立即数 | LW_MEM |
| LW_MEM | MDR ← M\[ALUOut\] | LW_WB |
| LW_WB | R\[rd\] ← MDR | FETCH |
| SW_ADDR | ALUOut ← A + S 型立即数 | SW_MEM |
| SW_MEM | M\[ALUOut\] ← B | FETCH |
| BEQ | 若 A = B，PC ← ALUOut | FETCH |
| JAL | R\[rd\] ← PC（已是旧 PC + 4）；PC ← 旧 PC + J 型立即数 | FETCH |

所有指令共用开头的 FETCH 和 DECODE 两步；DECODE 之后，分派表按 `opcode` 跳到这条指令自己的微程序。于是 `beq` 和 `jal` 用 3 个周期，`add`、`addi`、`sw` 用 4 个，`lw` 用 5 个。写成代码，控制存储器和分派表就是两张表：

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

现在 `step()` 每次执行一个时钟周期，也就是一条微指令。它先根据当前状态算出这一拍所有组合逻辑的值，然后在时钟沿一起更新所有寄存器。完整代码见 `code/s9.c`，下面是时钟沿的部分：

```c
  // ---- 时钟沿到来，所有状态同时更新 ----
  if (u.memwrite) MEM(aluout) = rb;
  if (u.memread) mdr = memout;
  if (u.irwrite) { ir = memout; oldpc = pc; }
  if (u.abwrite) { ra = x[rs1]; rb = x[rs2]; }
  if (u.wb != WB_NONE && rd != 0) x[rd] = wbval;
  if (u.pcwrite == PC_ALU || (u.pcwrite == PC_IF_EQ && ra == rb))
    pc = u.pcwrite == PC_ALU ? alu : aluout;
  aluout = alu;                                    // ALUOut 每拍都锁存 ALU 结果
  upc = next;
}
```

微程序的思想由威尔克斯在 1951 年提出。它的主要优点是灵活，增加一条复杂指令只需修改微码而不必改动电路，甚至可以在芯片出厂后打补丁。IBM System/360 用微程序让同一套指令集跑在从低端到高端的一系列机器上。今天的 x86 处理器仍然把复杂指令拆成内部的微操作（micro-op）执行，出厂后也还在通过更新微码修正硬件缺陷。

::: 参见
想亲手造一台：南京大学 PA 实验从 NEMU 模拟器起步，“一生一芯”从模拟器一路做到能流片的处理器，伯克利 CS61C 的 Project 3 在 Logisim 里搭出单周期数据通路，Nand2Tetris 第 5 章用十几个芯片拼出一台完整的计算机。
:::

## 参考来源

- UC Berkeley CS61C《Great Ideas in Computer Architecture》：2026 秋 L20 "Datapath I"、L21 "Datapath II"、L22 "Control"；课程笔记 "State Elements on the Datapath"、"Control Logic Design"、"Instruction Timing"、"Control and Status Registers"；Project 3
- ETH Zürich《Digital Design and Computer Architecture》：2026 春 Lecture 7 "The von Neumann Model & ISA"、Lecture 10 "Microarchitecture Fundamentals & Single-Cycle Design"、Lecture 11 "Multi-Cycle & Pipelined Design"
- 中国科学院大学“一生一芯”：v26.07 讲义 F4“计算机系统的状态机模型”、F5“支持数列求和的简单处理器”、E5“功能完备的迷你 RISC-V 处理器”、B1“异常处理和简易操作系统”
- 南京大学《计算机系统基础》实验（ICS PA）2026 版讲义：2.1“不停计算的机器”、2.2“RTFM 与 RTFSC”
- 《The Elements of Computing Systems》（Nand2Tetris）：第 5 章 "Computer Architecture"
- RISC-V International：《The RISC-V Instruction Set Manual, Volume I: Unprivileged ISA》第 2 章 "RV32I Base Integer Instruction Set"；《Volume II: Privileged Architecture》第 3 章 "Machine-Level ISA"

本小节的图均为本书自绘，源文件在 `fig/` 目录；代码在 `code/` 目录。
