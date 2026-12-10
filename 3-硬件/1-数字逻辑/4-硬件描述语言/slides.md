# 硬件描述语言

## 把网表写成 Verilog 模块

<!-- 大纲 用文本描述电路 -->

::: {.并排 left=48%}
![](fig/mux2.svg){width=100%}

```verilog
module mux2_gates (
  input  a,
  input  b,
  input  s,
  output y
);
  wire ns, t0, t1;
  not g0 (ns, s);
  and g1 (t0, ns, a);
  and g2 (t1, s, b);
  or  g3 (y, t0, t1);
endmodule
```

```verilog
module mux2 #(
  parameter W = 1
) (
  input  [W-1:0] a,
  input  [W-1:0] b,
  input          s,
  output [W-1:0] y
);
  assign y = s ? b : a;
endmodule
```
:::

模块记录端口、门和连线，与网表一一对应。行为描述只写输出怎样由输入决定，选用哪些门留给综合工具。

## 组合逻辑用 assign 和 always @* 描述

::: {.并排 left=42%}
![](fig/alu.svg){width=100%}

```verilog
  localparam ADD = 4'd0, SUB = 4'd1, AND = 4'd2, OR = 4'd3, XOR = 4'd4,
             SLL = 4'd5, SRL = 4'd6, SRA = 4'd7, SLT = 4'd8, SLTU = 4'd9;

  // assign 描述一条线的值，右边的信号一变，左边随之而变。
  wire [31:0] sum  = a + b;
  wire [31:0] diff = a - b;
  wire [4:0]  sh   = b[4:0];
  wire        lt   = $signed(a) < $signed(b);
  wire        ltu  = a < b;

  // always @* 把一段按顺序执行的代码当作组合逻辑，其中读到的信号一变就重新执行。
  always @* begin
    case (op)
      ADD:     y = sum;
      SUB:     y = diff;
      AND:     y = a & b;
      OR:      y = a | b;
      XOR:     y = a ^ b;
      SLL:     y = a << sh;
      SRL:     y = a >> sh;
      SRA:     y = $signed(a) >>> sh;
      SLT:     y = {31'b0, lt};
      SLTU:    y = {31'b0, ltu};
      default: y = 32'b0;
    endcase
  end
```
:::

always @* 块中读到的信号一变，整个块就重新执行。每条路径都要给 y 赋值，所以 case 里必须有 default。

## 时序逻辑用 always @(posedge clk) 描述

::: {.并排 left=50%}
![](fig/regfile.svg){width=100%}

```verilog
  reg [31:0] regs [1:31];

  // 读口是组合逻辑，没有时钟；读 x0 得到常数 0。
  assign rdata1 = (rs1 == 5'd0) ? 32'd0 : regs[rs1];
  assign rdata2 = (rs2 == 5'd0) ? 32'd0 : regs[rs2];

  // 写口只在时钟上升沿起作用；写 x0 被忽略。
  always @(posedge clk) begin
    if (we && rd != 5'd0)
      regs[rd] <= wdata;
  end
```
:::

两个读口是组合逻辑，用 assign 写成。写口只在时钟上升沿起作用，x0 没有存储单元，读出时直接给出常数 0。

## 阻塞赋值与非阻塞赋值

::: {.并排 left=46%}
![](fig/swap.svg){width=100%}

```verilog
  always @(posedge clk) begin
    if (load) begin
      a <= a_in;
      b <= b_in;
    end else begin
      a <= b;
      b <= a;
    end
  end
```

```c
void step_nb(void) {
  uint8_t next_a = b, next_b = a;
  a = next_a;
  b = next_b;
}

void step_blk(void) {
  a = b;
  b = a;
}
```
:::

非阻塞赋值 `<=` 的右边都在时钟沿之前的旧值上求值，相当于 C 模拟器里先算出新值、再一起更新的两段结构。换成阻塞赋值 `=`，两个寄存器都会变成 b。

## 单周期处理器的数据通路

<!-- 大纲 写一台处理器 -->

::: {.并排 left=56%}
![](fig/datapath.svg){width=100%}

```verilog
  // ALU 和它前面的两个选择器。alusel 为 1 时，由指令的第 30 位区分 add 和 sub。
  wire [31:0] a = asel ? pc : ra;
  wire [31:0] b = bsel ? imm : rb;
  wire        sub = alusel && inst[30];
  wire [31:0] alu_out;
  alu alu0 (.a(a), .b(b), .op(sub ? ALU_SUB : ALU_ADD),
            .y(alu_out));
```

```verilog
  wire        breq    = (ra == rb);
  wire        taken   = jump || (branch && breq);
  wire [31:0] next_pc = taken ? alu_out : pc + 32'd4;
```
:::

cpu 模块实例化控制存储器、寄存器堆和 ALU，按名字把端口接到自己的线上，两块存储器由测试平台提供。除了寄存器堆，cpu 自己的状态只有带异步复位的 PC。

## 控制存储器写成一条 case 语句

::: 上下
![](fig/control.svg){width=62%}

```verilog
  assign {immsel, asel, bsel, alusel, memrw, regwen, wbsel, branch, jump} = word;
```

```verilog
      7'h33: word = {IMM_I, 1'b0, 1'b0, ALU_FUNCT, 1'b0, 1'b1, WB_ALU, 1'b0, 1'b0};
      7'h13: word = {IMM_I, 1'b0, 1'b1, ALU_ADD,   1'b0, 1'b1, WB_ALU, 1'b0, 1'b0};
      7'h03: word = {IMM_I, 1'b0, 1'b1, ALU_ADD,   1'b0, 1'b1, WB_MEM, 1'b0, 1'b0};
      7'h23: word = {IMM_S, 1'b0, 1'b1, ALU_ADD,   1'b1, 1'b0, WB_ALU, 1'b0, 1'b0};
      7'h63: word = {IMM_B, 1'b1, 1'b1, ALU_ADD,   1'b0, 1'b0, WB_ALU, 1'b1, 1'b0};
      7'h6f: word = {IMM_J, 1'b1, 1'b1, ALU_ADD,   1'b0, 1'b1, WB_PC4, 1'b0, 1'b1};
```
:::

写在赋值左边的拼接把 11 位的控制字拆给 9 个控制信号。case 的每个分支是表里的一行，与 3.2.1 中 s7.c 的 rom 逐项相同。

## 用 Verilator 仿真并与 C 模拟器比对

<!-- 大纲 仿真与综合 -->

::: {.并排 left=50%}
![](fig/flow.svg){width=100%}

```verilog
    clk = 0; rst = 0;
    #1 rst = 1; #1 rst = 0;
    repeat (cycles) begin
      #1 clk = 1; #1 clk = 0;
      $write("%h", pc);
      for (i = 1; i < 32; i = i + 1) $write(" %h", dut.rf.regs[i]);
      $write("\n");
    end
```
:::

求和循环、函数调用和 40 个随机程序在每个周期的 PC 和寄存器都与 C 模拟器相同。测试平台里的延时、文件读入和打印只用于仿真。

## Yosys 把代码综合成门

::: {.并排 left=46%}
![](fig/synth.svg){width=100%}

```text
=== cpu ===
   Number of cells:               9369
     $_DFFE_PP0P_                    2
     $_DFFE_PP_                    992
     $_DFF_PP0_                     30
     $_NAND_                      7038
     $_NOT_                       1307
```
:::

选择器的 assign 被综合成一个非门和三个与非门，与手工搭的相同。整台处理器展平后有 1024 个触发器和约 8300 个与非门和非门。

## 意外推断出的锁存器

<!-- 大纲 规范与构造语言 -->

::: {.并排 left=48%}
![](fig/latch.svg){width=100%}

```verilog
  always @* begin
    if (op == 2'd0)      y = a + b;
    else if (op == 2'd1) y = a - b;
    else if (op == 2'd2) y = a & b;
  end
```

```verilog
  always @* begin
    if (op == 2'd0)      y = a + b;
    else if (op == 2'd1) y = a - b;
    else if (op == 2'd2) y = a & b;
    else                 y = 8'd0;
  end
```
:::

op 为 3 时 y 没有被赋值，只能保持原值，于是综合出 8 个锁存器，Verilator 报告 LATCH 警告。补上最后的 else 之后，电路就是纯组合逻辑。

## 硬件构造语言 Chisel

::: 上下
![](fig/chisel.svg){width=72%}

```scala
  val sh = io.b(4, 0)
  io.y := MuxLookup(io.op, 0.U(32.W))(Seq(
    0.U -> (io.a + io.b),
    1.U -> (io.a - io.b),
    2.U -> (io.a & io.b),
    3.U -> (io.a | io.b),
    4.U -> (io.a ^ io.b),
    5.U -> (io.a << sh)(31, 0),
    6.U -> (io.a >> sh),
    7.U -> (io.a.asSInt >> sh).asUInt,
    8.U -> (io.a.asSInt < io.b.asSInt).asUInt,
    9.U -> (io.a < io.b).asUInt
  ))
```
:::

Chisel 的代码是一个生成电路的 Scala 程序，运行时得到 FIRRTL，再由 firtool 输出 Verilog。本书的测试环境没有安装 Chisel，不运行这段代码。
