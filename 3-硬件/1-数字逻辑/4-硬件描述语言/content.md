# 硬件描述语言

前三个小节用一个 Python 写的门级模拟器，从与非门一路搭出了选择器、ALU、触发器和寄存器堆。这样做的好处是每一个门都看得见，坏处也很明显：“时序逻辑与状态机”里的寄存器堆有约 2.3 万个门，靠函数调用把它们一个个连起来，已经接近手工的极限，而一台处理器还要大上许多。另一方面，3.2.1 用 C 写的模拟器只用几十行就描述了整台单周期处理器，读起来很清楚，但它是一个顺序执行的程序，不能直接变成电路。

硬件描述语言（hardware description language，HDL）介于两者之间。它像程序一样用文本书写，可以在计算机上仿真；它描述的又是电路，有专门的工具把它自动翻译成门和触发器，这一步叫作综合（synthesis）。今天几乎所有的数字芯片都是这样设计的。本小节用最常用的硬件描述语言 Verilog，把 3.2.1 第 7 步的单周期处理器，即数据通路加控制存储器的那一台，重新写一遍，并与那里的 C 模拟器逐段对照。

演进的线索是这样的。先把二选一选择器从网表改写成 Verilog 模块，再用前两个小节的 ALU 和寄存器堆作例子，学习组合逻辑和时序逻辑的写法；接着讲阻塞赋值与非阻塞赋值的区别，它对应 C 模拟器里“先算组合值、再在时钟沿更新”的两段结构。然后写出处理器的数据通路和控制存储器，用 Verilator 仿真并与 C 模拟器逐周期比对，用 Yosys 综合成门。最后讲常见的错误和编码规范，并简要介绍 Chisel 这类硬件构造语言。

代码在 `code/` 目录下，每个 `.v` 文件是一个 Verilog 模块，`tb_` 开头的是测试平台。`python3 test.py` 用 Verilator 5.032、Yosys 0.52 和 Icarus Verilog 12 运行全部测试，所有可综合的模块在 Verilator 的 `-Wall` 下都没有警告。

## 从网表到 Verilog 模块

“门电路与组合逻辑”里，二选一选择器是一个由 4 个门组成的网表：一个非门算出“非 s”，两个与门分别让 a 和 b 通过，最后一个或门把两路合起来。网表只记录三件事，即电路有哪些输入和输出，有哪些门，以及每个门的输入和输出接在哪根线上。Verilog 的模块（module）记录的正是这三件事。

![把二选一选择器的网表写成 Verilog 模块。门和连线与“门电路与组合逻辑”里的相同，蓝色的是模块的边界、端口、线名和门的实例名，它们都会出现在代码里。](fig/mux2.svg){width=62%}

```verilog
// 写成门级网表的二选一多路选择器。每个 not、and、or 是一个门的实例，
// 括号里第一项是输出，其余是输入。线的名字与网表里的相同。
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

`module` 和 `endmodule` 之间是一个模块，模块名后面的括号里列出端口（port），每个端口注明方向，`input` 是输入，`output` 是输出。`wire` 声明模块内部的线。`not`、`and`、`or` 是 Verilog 内建的门，每一行实例化（instantiate）一个门，`g0` 到 `g3` 是实例名，括号里第一项是门的输出，其余是输入。这四行与 Python 网表里的四个条目一一对应，只是写法不同。

这种写法叫作结构描述，它只是把网表换了一种记法，规模大了照样难写。Verilog 更常用的是行为描述，只写输出怎样由输入决定，至于用哪些门实现，交给综合工具去决定：

```verilog
// 同一个选择器的行为写法只描述输出与输入的关系，选用哪些门留给综合工具决定。
// 参数 W 是数据的位宽，默认为 1。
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

`assign y = s ? b : a;` 声明 y 这根线的值始终等于 `s ? b : a`，`?:` 与 C 里的条件运算符含义相同。这里还用到了两样新东西。一是位向量（vector），`[W-1:0]` 表示一组 W 根线，最高位的下标是 W−1，最低位是 0，它对应门级模拟器里一组线的列表。二是参数（parameter），`#(parameter W = 1)` 让同一个模块可以实例化成不同的位宽，写 `mux2 #(.W(32))` 就得到一个 32 位的选择器，它就是 3.2.1 数据通路里的 BSel、WBSel 这样的部件。

`test.py` 用测试平台 `tb_mux2.v` 穷举 a、b、s 的全部 8 种取值，两种写法的输出都与 `s ? b : a` 相同。后面会看到，综合工具把这一行 `assign` 变回的电路，恰好也是一个非门加三个与非门。

## 组合逻辑的写法

ALU 是一块纯粹的组合逻辑。“运算电路”里的 ALU 用一个 4 位的运算码 op 选择十种运算之一，取值 0 到 9 依次是加、减、与、或、异或、逻辑左移、逻辑右移、算术右移、有符号小于和无符号小于。用 Verilog 写，它的结构仍然是“各个部件同时算，最后由选择器选出一个”：

![alu.v 的结构。十个运算部件同时工作，选择器按 op 选出一个结果。黑色的部件在代码里用 assign 声明的线写成，蓝色的部件写在 always @* 块里。](fig/alu.svg){width=66%}

在读代码之前，先说明 Verilog 里常数的写法。`4'd9` 表示一个 4 位宽、用十进制写出的 9，撇号前面是位宽，`d`、`b`、`h` 分别表示十进制、二进制和十六进制，所以 `32'b0` 是 32 位的 0，`7'h33` 是 7 位的十六进制数 33。`localparam` 给常数起名字，作用与 C 的 `enum` 相同。花括号 `{x, y}` 把几组线按顺序拼接（concatenation）成一组，左边的是高位，例如 `{31'b0, lt}` 是高 31 位为 0、最低位为 lt 的 32 位数。

```verilog
// 用组合逻辑的写法实现的 ALU，运算码与“运算电路”一节的相同。
module alu (
  input      [31:0] a,
  input      [31:0] b,
  input      [3:0]  op,
  output reg [31:0] y
);
  localparam ADD = 4'd0, SUB = 4'd1, AND = 4'd2, OR = 4'd3, XOR = 4'd4,
             SLL = 4'd5, SRL = 4'd6, SRA = 4'd7, SLT = 4'd8, SLTU = 4'd9;

  // assign 描述一条线的值，右边的信号一变，左边随之而变。
  wire [31:0] sum  = a + b;
  wire [31:0] diff = a - b;
  wire [4:0]  sh   = b[4:0];                 // 移位量只取低 5 位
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
endmodule
```

组合逻辑有两种写法。第一种是 `assign`，代码里 `wire [31:0] sum = a + b;` 是声明一根线并给它连上 `assign` 的简写。`+`、`-`、`<` 这些运算符直接描述加法器和比较器，综合工具会选用合适的电路来实现，例如“运算电路”里的先行进位加法器。Verilog 的运算默认把操作数当作无符号数，`$signed(a)` 把 a 当作补码表示的有符号数，所以 lt 是有符号比较，ltu 是无符号比较，`>>>` 作用在有符号数上时是算术右移。

第二种是 `always @*` 块。块里的语句像 C 一样从上到下执行，`@*` 表示块中读到的任何一个信号发生变化时，就把整个块重新执行一遍，所以输出始终由当前的输入决定，这正是组合逻辑的定义。`case` 与 C 的 `switch` 相似，但每个分支执行完不会落到下一个分支。块里被赋值的 y 必须声明成 `reg`，这是 Verilog 的历史遗留：`reg` 只表示“在 always 块里被赋值的变量”，并不意味着电路里有寄存器。这里的 y 就只是选择器的输出线。

注意 `default` 那一行。op 有 16 种取值，只有 10 种有定义，`default` 保证无论 op 是什么，y 都被赋了值。如果漏掉它，电路就要在 op 取其余值时“保持 y 原来的值”，组合逻辑做不到这一点，综合工具只能加入锁存器，本小节后面会专门讨论这个错误。

`test.py` 用 4600 组测试向量检查这个 ALU，其中 1600 组是边界值（0、1、31、32、最大的正数、最小的负数、全 1 等）与全部 16 种 op 的组合，其余是随机数，结果都与 Python 的整数运算一致。

## 时序逻辑的写法

时序逻辑只有在时钟沿才改变状态。用 Verilog 描述它，要用 `always @(posedge clk)`，意思是在 clk 的每个上升沿（positive edge）执行一次这个块。下面是 3.2.1 用的那种两个读口、一个写口的寄存器堆：

![regfile.v 的结构。灰底的是数组 regs 里的 31 个寄存器。蓝色的写口写在 always @(posedge clk) 块里，只在时钟上升沿起作用；黑色的两个读口用 assign 写成，是组合逻辑。](fig/regfile.svg){width=78%}

```verilog
// 用时序逻辑的写法实现的寄存器堆，有两个读口和一个写口。
module regfile (
  input         clk,
  input         we,
  input  [4:0]  rs1,
  input  [4:0]  rs2,
  input  [4:0]  rd,
  input  [31:0] wdata,
  output [31:0] rdata1,
  output [31:0] rdata2
);
  reg [31:0] regs [1:31];                    // x0 没有存储单元

  // 读口是组合逻辑，没有时钟；读 x0 得到常数 0。
  assign rdata1 = (rs1 == 5'd0) ? 32'd0 : regs[rs1];
  assign rdata2 = (rs2 == 5'd0) ? 32'd0 : regs[rs2];

  // 写口只在时钟上升沿起作用；写 x0 被忽略。
  always @(posedge clk) begin
    if (we && rd != 5'd0)
      regs[rd] <= wdata;
  end
endmodule
```

`reg [31:0] regs [1:31];` 声明一个数组，它有 31 个元素，下标从 1 到 31，每个元素是 32 位。这与“时序逻辑与状态机”的做法相同，x0 根本没有存储单元，读口在地址为 0 时直接给出常数 0，写口忽略对 x0 的写入。读口用 `assign` 写成，地址一变，数据随之而变，不需要等时钟。写口在 always 块里，只在上升沿、并且 we 为 1 时更新 `regs[rd]`；其余时候寄存器保持原值，这在时序逻辑里是自然的事，因为触发器本来就会保持。

写口的赋值用的是 `<=`，不是前面 ALU 里的 `=`。它叫作非阻塞赋值，是下一节的主题。

`test.py` 用同一组输入驱动 Verilog 的寄存器堆和“时序逻辑与状态机”里描述寄存器堆行为的 C 程序 `regfile_ref.c`：先把 x1 到 x31 各写一遍，再往 x0 写一次，最后是 500 个周期的随机读写，两者每个周期读出的值都相同。

## 阻塞赋值与非阻塞赋值

3.2.1 的 C 模拟器里，`step()` 总是分成两段：先用当前的状态算出所有组合逻辑的值，存进局部变量；最后才改写 PC、寄存器和存储器这些状态。第 9 步的多周期处理器把这一点写得最清楚，它的末尾有一段注释为“时钟沿到来，所有状态同时更新”的代码。这样分两段，是因为硬件里所有触发器在同一个时钟沿同时采样，采到的都是时钟沿之前的旧值。C 是顺序执行的，如果一边算一边改状态，后面的语句读到的就是已经改过的新值。

Verilog 的两种赋值，正是为了区分这两种情形。阻塞赋值（blocking assignment）`=` 与 C 的赋值相同，执行到这一句，左边立刻变成新值，后面的语句读到的就是新值。非阻塞赋值（nonblocking assignment）`<=` 执行到这一句时，只计算右边的值并记下来，左边要等到这一时刻所有的块都执行完，才统一更新。所以在一个时钟沿上，所有 `<=` 的右边读到的都是时钟沿之前的旧值，这与触发器的行为一致，也就是 C 模拟器里先算后写的两段结构。

用一个最小的例子来看两者的差别。两个 8 位寄存器 a 和 b，load 为 1 时装入初值，此后每个周期互换一次：

![load 为 0 时两种写法描述的电路，图中省略了 load 和它控制的选择器。左边是非阻塞赋值，两根反馈线交叉，两个寄存器互换。右边是阻塞赋值，两个寄存器的输入都接到 b 的输出上。](fig/swap.svg){width=66%}

```verilog
  always @(posedge clk) begin
    if (load) begin
      a <= a_in;
      b <= b_in;
    end else begin
      a <= b;                      // 两个右边都在时钟沿之前的旧值上求值，
      b <= a;                      // 然后两个寄存器同时更新，于是两者互换
    end
  end
```

C 里要写出同样的行为，必须先把新值算进局部变量，再一起赋值，这就是 `step_nb`；`step_blk` 是直接照搬两句赋值的写法：

```c
void step_nb(void) {
  uint8_t next_a = b, next_b = a;  // 先算新值，右边用的都是时钟沿之前的旧值
  a = next_a;                      // 时钟沿到来时再一起改写
  b = next_b;
}

void step_blk(void) {
  a = b;                           // 直接赋值，立刻生效
  b = a;                           // 读到的是已经改过的 a
}
```

把 `swap_nb.v` 里的 `<=` 换成 `=`，就得到 `swap_blk.v`，它和 `step_blk` 一样是错的。`a = b;` 执行之后 a 已经是 b 的值，下一句 `b = a;` 读到的是这个新值，于是 b 保持不变，两个寄存器都变成了 b：

```verilog
  always @(posedge clk) begin
    if (load) begin
      a = a_in;
      b = b_in;
    end else begin
      a = b;                       // a 立刻变成 b
      b = a;                       // 这里读到的已经是新的 a，也就是 b 自己
    end
  end
```

测试平台 `tb_swap.v` 把两个模块并排放在一起，装入 3 和 5 之后运行，每个周期打印一次两组寄存器的值：

```text
nb  3 5
blk 3 5
nb  5 3
blk 5 5
nb  3 5
blk 5 5
nb  5 3
blk 5 5
```

`test.py` 检查了这组输出与 `swap.c` 的输出完全相同。这不只是仿真上的差别。综合工具对 `swap_blk.v` 的理解与仿真一致，会综合出图中右边的电路；`test.py` 把 Yosys 综合出的门级网表再用 Icarus Verilog 仿真一遍，得到的仍是上面这组输出。Verilator 对这种写法给出 `BLKSEQ` 警告，提示时序逻辑里用了阻塞赋值。

由此得到 Verilog 里最重要的一条规则：时序逻辑的 always 块里只用 `<=`，组合逻辑的 always 块里只用 `=`。组合逻辑里用 `=`，是因为那里需要顺序执行的语义，前一句算出的中间结果要立刻给后一句用。时序逻辑里用 `=` 还有一个更隐蔽的问题。如果两个 `always @(posedge clk)` 块用阻塞赋值读写同一个变量，仿真器先执行哪一个块，标准并没有规定，结果会随仿真器而变，这叫作竞争（race）。

## 单周期处理器的数据通路

现在可以把 3.2.1 第 7 步的处理器写出来了。整台处理器是一个名为 cpu 的模块，它实例化 3 个子模块，即控制存储器 control、寄存器堆 regfile 和 ALU。指令存储器和数据存储器不放在 cpu 里，而是通过端口接到外面，由测试平台提供。这样做的原因是存储器在真实芯片里通常不由综合工具用触发器搭出，而是用专门设计的 SRAM 阵列（见“时序逻辑与状态机”），或者使用 FPGA 上现成的存储块。

![3.2.1 第 7 步的数据通路与 cpu.v 的对应。蓝框的部件是 cpu.v 实例化的三个子模块，蓝色的字是实例名和 cpu.v 里的线名；两块存储器由测试平台 tb_cpu.v 提供，画成灰色虚线框。](fig/datapath.svg){width=96%}

模块的端口和指令字段如下：

```verilog
module cpu (
  input         clk,
  input         rst,          // 复位信号，为 1 时把 PC 清零
  output [31:0] pc,
  input  [31:0] inst,         // 指令存储器读出的指令，地址是 pc
  output [31:0] daddr,        // 数据存储器的地址、写数据和写使能
  output [31:0] dwdata,
  output        dwe,
  input  [31:0] drdata        // 数据存储器读出的数据
);
  localparam ALU_ADD = 4'd0, ALU_SUB = 4'd1;      // 与 alu.v 里的运算码相同

  // 取指令中的字段。拆字段只是接线。
  wire [6:0] opcode = inst[6:0];
  wire [4:0] rd     = inst[11:7];
  wire [4:0] rs1    = inst[19:15];
  wire [4:0] rs2    = inst[24:20];
```

`inst[11:7]` 取出 inst 的第 11 到 7 位，它就是 3.2.1 里的 `BITS(inst, 11, 7)`。在硬件里这只是把指令的 5 根线接到寄存器堆的地址端，不需要任何门。

接下来是控制存储器的实例和立即数生成器：

```verilog
  // 控制存储器
  wire [1:0] immsel, wbsel;
  wire       asel, bsel, alusel, memrw, regwen, branch, jump;
  control ctl (.opcode(opcode), .immsel(immsel), .asel(asel), .bsel(bsel),
               .alusel(alusel), .memrw(memrw), .regwen(regwen), .wbsel(wbsel),
               .branch(branch), .jump(jump));

  // 立即数生成器按四种格式拼出立即数，并符号扩展到 32 位。
  wire [31:0] imm_i = {{20{inst[31]}}, inst[31:20]};
  wire [31:0] imm_s = {{20{inst[31]}}, inst[31:25], inst[11:7]};
  wire [31:0] imm_b = {{20{inst[31]}}, inst[7], inst[30:25], inst[11:8], 1'b0};
  wire [31:0] imm_j = {{12{inst[31]}}, inst[19:12], inst[20], inst[30:21], 1'b0};
  reg  [31:0] imm;
  always @* begin
    case (immsel)
      2'd0:    imm = imm_i;
      2'd1:    imm = imm_s;
      2'd2:    imm = imm_b;
      default: imm = imm_j;
    endcase
  end
```

实例化子模块的写法与前面实例化门相同，`control ctl (...)` 中 control 是模块名，ctl 是实例名。括号里的 `.opcode(opcode)` 叫作按名连接，点后面是子模块的端口名，括号里是 cpu 里的线名，这样写不会因为端口的顺序记错而接错线。

立即数生成器用到了拼接的另一种形式。`{20{inst[31]}}` 把 inst 的第 31 位重复 20 次，这就是符号扩展：立即数的最高位是符号位，把它复制到高位上。所以 `{{20{inst[31]}}, inst[31:20]}` 就是 3.2.1 里的 `SEXT(BITS(inst, 31, 20), 12)`。B 型和 J 型立即数的各段在指令里的位置不连续，3.2.1 用移位和按位或把它们拼起来，这里直接按从高到低的顺序写在花括号里。它们的最高位 imm[12] 和 imm[20] 本身就是 inst 的第 31 位，所以与符号扩展的部分合在一起写成 `{20{inst[31]}}` 和 `{12{inst[31]}}`；末尾的 `1'b0` 是总为 0 的最低位。四种立即数同时算出，再由 `always @*` 里的 `case` 按 immsel 选一个，它就是 ImmSel 选择器。

然后是寄存器堆、ALU 和它前面的两个选择器：

```verilog
  // 寄存器堆
  wire [31:0] ra, rb, wb;
  regfile rf (.clk(clk), .we(regwen), .rs1(rs1), .rs2(rs2), .rd(rd),
              .wdata(wb), .rdata1(ra), .rdata2(rb));

  // ALU 和它前面的两个选择器。alusel 为 1 时，由指令的第 30 位区分 add 和 sub。
  wire [31:0] a = asel ? pc : ra;
  wire [31:0] b = bsel ? imm : rb;
  wire        sub = alusel && inst[30];
  wire [31:0] alu_out;
  alu alu0 (.a(a), .b(b), .op(sub ? ALU_SUB : ALU_ADD),
            .y(alu_out));
```

ALU 是上一节的十种运算的 ALU，这里只用到加和减两种。alusel 为 1 时由指令的第 30 位决定做减法还是加法，这与 3.2.1 里的 `sub` 变量相同。

最后是写回、下一个 PC 和 PC 寄存器：

```verilog
  // 数据存储器的接口和写回选择器
  assign daddr  = alu_out;
  assign dwdata = rb;
  assign dwe    = memrw;
  assign wb = wbsel == 2'd0 ? alu_out : wbsel == 2'd1 ? drdata : pc + 32'd4;

  // 分支条件成立或无条件跳转时，下一个 PC 取 ALU 算出的目标。
  wire        breq    = (ra == rb);
  wire        taken   = jump || (branch && breq);
  wire [31:0] next_pc = taken ? alu_out : pc + 32'd4;

  // cpu 模块自己保存的状态只有 PC，它是一个带异步复位的寄存器。
  reg [31:0] pc_reg;
  assign pc = pc_reg;
  always @(posedge clk or posedge rst) begin
    if (rst) pc_reg <= 32'd0;
    else     pc_reg <= next_pc;
  end
endmodule
```

除了寄存器堆，整个 cpu 模块里的状态只有 PC，其余都是组合逻辑。C 模拟器的 pc 是一个全局变量，程序开始时自动为 0；硬件通电时触发器的值是不确定的，所以要有一个复位信号 rst。`always @(posedge clk or posedge rst)` 表示在 clk 或 rst 的上升沿执行这个块，rst 为 1 时 PC 立刻清零，不必等时钟，这叫作异步复位。

把这段代码与 3.2.1 第 7 步的 `step()` 并排读，可以发现几乎每一行都能找到对应。不同的是，C 里语句的先后顺序决定了计算的顺序，Verilog 里 `assign` 的先后顺序无关紧要，所有的线同时存在，任何一根线的值变了，读它的线都会随之更新。

## 控制存储器

3.2.1 第 7 步把控制信号排成一张表，存进一块以 opcode 为地址的只读存储器，表里的一行就是一组控制信号。Verilog 版本用一个 11 位的控制字 word 表示一行，各个控制信号在 word 里按固定的位置排列：

![control.v 里的控制存储器。每一行是一个 11 位的控制字 word，按列拆成 9 个控制信号；第二行标出每个信号在 word 里占的位。蓝色的一行是 lw 的控制字。](fig/control.svg){width=86%}

例如 lw 的控制字中，immsel 为 00 表示选 I 型立即数，bsel 为 1 表示 ALU 的第二个输入取立即数，regwen 为 1 表示写寄存器，wbsel 为 01 表示写回从存储器读出的数据，其余各位为 0，整个控制字是二进制的 `00010010100`。

```verilog
  localparam IMM_I = 2'd0, IMM_S = 2'd1, IMM_B = 2'd2, IMM_J = 2'd3;
  localparam WB_ALU = 2'd0, WB_MEM = 2'd1, WB_PC4 = 2'd2;
  localparam ALU_ADD = 1'b0, ALU_FUNCT = 1'b1;

  reg [10:0] word;
  assign {immsel, asel, bsel, alusel, memrw, regwen, wbsel, branch, jump} = word;

  always @*
    case (opcode)
      //             immsel asel  bsel  alusel     memrw regwen wbsel  branch jump
      7'h33: word = {IMM_I, 1'b0, 1'b0, ALU_FUNCT, 1'b0, 1'b1, WB_ALU, 1'b0, 1'b0};
      7'h13: word = {IMM_I, 1'b0, 1'b1, ALU_ADD,   1'b0, 1'b1, WB_ALU, 1'b0, 1'b0};
      7'h03: word = {IMM_I, 1'b0, 1'b1, ALU_ADD,   1'b0, 1'b1, WB_MEM, 1'b0, 1'b0};
      7'h23: word = {IMM_S, 1'b0, 1'b1, ALU_ADD,   1'b1, 1'b0, WB_ALU, 1'b0, 1'b0};
      7'h63: word = {IMM_B, 1'b1, 1'b1, ALU_ADD,   1'b0, 1'b0, WB_ALU, 1'b1, 1'b0};
      7'h6f: word = {IMM_J, 1'b1, 1'b1, ALU_ADD,   1'b0, 1'b1, WB_PC4, 1'b0, 1'b1};
      // 表里没有的操作码得到全 0 的控制字，与 s7.c 相同
      default: word = 11'b0;
    endcase
```

`assign {immsel, asel, ..., jump} = word;` 把拼接写在赋值的左边，作用是把 word 从高位到低位依次拆开，分给各个控制信号，2 位的 immsel 得到最高的两位，jump 得到最低位。`case` 的每一个分支是表里的一行，常数名与 3.2.1 的 `s7.c` 里的 `enum` 相同，列的顺序也与 `s7.c` 里 `rom` 的列相同：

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

`test.py` 从两个文件里分别读出这 6 行，逐项比较，还检查了图中的每一位与 `control.v` 相同。表里没有的操作码在 C 里得到全 0 的一行，在 Verilog 里由 `default` 给出全 0 的控制字，两者也一致。

3.2.1 说过，同一张表既可以存进 ROM，也可以化简成门电路，后者叫作硬布线控制。用 `case` 写的这张表交给综合工具，得到的是后者，Yosys 把它化简成了 36 个门。

## 用 Verilator 仿真并与 C 模拟器比对

Verilator 是一个开源的 Verilog 仿真器，它把 Verilog 翻译成 C++，再用 C++ 编译器编译成可执行文件，因此速度很快。要运行处理器，还需要一个测试平台（testbench），它是一个没有端口的顶层模块，负责提供存储器、产生时钟和复位、装入程序、打印结果。测试平台只用于仿真，不会被综合，所以可以使用许多不可综合的写法。

![test.py 怎样把 Verilog 处理器与 3.2.1 的 C 模拟器逐周期比对。上面一行是 3.2.1 已有的 C 模拟器，下面一行是本小节的 Verilator 仿真（蓝色）。两个可执行文件读入同一个程序，各自每个周期打印一行。](fig/flow.svg){width=90%}

测试平台里的存储器用两个数组表示，读口是组合的，数据存储器的写口在时钟沿写入，与 3.2.1 的设定相同：

```verilog
  // 存储器各 4 KiB，只用地址的第 11 到 2 位按字寻址，其余位不起作用。
  wire [9:0] iindex = pc[11:2];
  wire [9:0] dindex = daddr[11:2];
  wire       unused = &{1'b0, pc[31:12], pc[1:0], daddr[31:12], daddr[1:0]};

  assign inst   = imem[iindex];              // 两块存储器的读口都是组合的
  assign drdata = dmem[dindex];
  always @(posedge clk)
    if (dwe) dmem[dindex] <= dwdata;         // 写口在时钟沿写入
```

两块存储器各有 1024 个字，按字寻址只用到地址的第 11 到 2 位。Verilator 的 `-Wall` 会对没有用到的位给出 `UNUSED` 警告，`unused` 这一行把它们与 0 相与，表明这些位是有意不用的，这是 Verilator 文档推荐的写法。

`initial` 块在仿真开始时执行一次，它是测试平台的主程序：

```verilog
  initial begin
    for (i = 0; i < 1024; i = i + 1) begin imem[i] = 32'd0; dmem[i] = 32'd0; end
    for (i = 1; i < 32; i = i + 1) dut.rf.regs[i] = 32'd0;
    if (!$value$plusargs("prog=%s", prog)) $fatal(1, "缺少 +prog");
    if (!$value$plusargs("cycles=%d", cycles)) $fatal(1, "缺少 +cycles");
    $readmemh(prog, imem);

    clk = 0; rst = 0;
    #1 rst = 1; #1 rst = 0;                  // 复位把 PC 清零
    repeat (cycles) begin
      #1 clk = 1; #1 clk = 0;                // 一个时钟周期
      $write("%h", pc);
      for (i = 1; i < 32; i = i + 1) $write(" %h", dut.rf.regs[i]);
      $write("\n");
    end
```

这里有几样只能用于仿真的写法。`#1` 表示等待一个时间单位，`clk = 1` 和 `clk = 0` 交替执行就产生了时钟。`$readmemh` 从文件读入十六进制的机器码，`$value$plusargs` 读取命令行上 `+prog=` 和 `+cycles=` 形式的参数，`$write` 和 `$display` 相当于 C 的 `printf`。`dut.rf.regs[i]` 是层次化引用，它穿过模块的边界，直接读取 cpu 里的寄存器堆实例 rf 里的数组。Verilog 里的变量在仿真开始时的值是不确定的，Icarus Verilog 把它显示为 x，所以测试平台先把存储器和寄存器清零，与 C 里全局变量的初值保持一致。Verilator 要打开 `--timing` 选项，才会按 `#1` 这样的延时执行。

C 的一边，`trace.c` 把 3.2.1 的 `s7.c` 原样编译进来，按同样的格式每个周期打印一行。`test.py` 用 3.2.1 `test.py` 里的两个程序做比对：一个是求 10 + 9 + … + 1 的循环，运行 43 个周期，结果 55 存进地址 512 再读回 x3；另一个是函数调用。此外还随机生成 40 个程序，混合了全部 7 种指令和表里没有的操作码，分支和跳转的目标都落在程序之内，每个程序运行 300 个周期。比对的部分输出如下：

```text
PASS 求和循环：Verilator 与 C 模拟器逐周期一致
PASS 求和循环：x1=55
PASS 求和循环：M[512]=55
PASS 函数调用：Verilator 与 C 模拟器逐周期一致
PASS 40 个随机程序各运行 300 个周期，每周期的 PC、x1 到 x31 都与 C 模拟器相同
```

每个周期的 PC 和 31 个寄存器都相同，说明 Verilog 处理器与 C 模拟器是同一台机器。同样的测试平台也用 Icarus Verilog 运行了一遍，结果相同。Icarus Verilog 按标准规定的事件调度逐个事件地解释执行，Verilator 则事先分析整个设计，把它编译成按固定顺序求值的代码。两种做法相差很大，结果却一致，说明代码里没有依赖某一个仿真器行为的写法。用一个简单、可信的模型去检查一个复杂的设计，在工程上叫作参考模型（reference model）比对，处理器设计团队正是这样检查他们的设计的。

## 用 Yosys 综合

仿真只说明代码的行为对，综合才把它变成电路。Yosys 是一个开源的综合工具，它先把 always 块翻译成选择器和触发器，再做常数传播、删除无用逻辑等优化，最后把电路映射成指定的一组门。先看最小的例子，`mux2.v` 的那一行 `assign`：

![Yosys 把 mux2.v 的一行 assign 综合成门级网表。下面是用 abc -g NAND 映射到与非门之后的结果，即三个与非门和一个非门（蓝色），线名 _0_、_1_、_2_ 是 Yosys 起的。](fig/synth.svg){width=54%}

结果与“门电路与组合逻辑”里手工搭的选择器完全相同：一个非门算出非 s，再用两级与非门实现积之和。综合工具做的，正是前三个小节手工做过的事。

对整台处理器，先把层次展平（flatten），即把子模块的内容全部复制进 cpu，再综合并映射成与非门，Yosys 报告的统计如下：

```text
=== cpu ===
   Number of cells:               9369
     $_DFFE_PP0P_                    2
     $_DFFE_PP_                    992
     $_DFF_PP0_                     30
     $_NAND_                      7038
     $_NOT_                       1307
```

单元名里的 `DFF` 是 D 触发器，第一个 P 表示在时钟上升沿触发，`E` 表示带使能端。992 个带使能、不带复位的触发器是寄存器堆的 31 × 32 位。PC 的 32 个触发器带有复位到 0 的功能（名字里的 `P0`），其中两个还带了使能端，这是因为 PC 的最低两位在加 4 时不变，Yosys 把“保持原值”的那一路选择器换成了触发器的使能端。其余 8345 个与非门和非门是全部的组合逻辑。“时序逻辑与状态机”里的门级寄存器堆有约 2.3 万个门，那是因为每个触发器都用 13 个门搭成；这里触发器是现成的单元，组合逻辑只有约 8000 个门。

如果不展平，各个模块分别综合，得到的单元数如下：

```text
=== alu ===
   Number of cells:               1429
=== control ===
   Number of cells:                 36
=== cpu ===
   Number of cells:                391
=== regfile ===
   Number of cells:               3069
```

单独综合 alu 时，Yosys 不知道 cpu 只会让它做加法和减法，只能把十种运算都做出来，所以它有 1429 个单元。展平以后，op 的高 3 位在 cpu 里恒为 0，常数传播就把移位器、逻辑运算和比较器全部删掉了。这也说明了综合工具的工作方式：它不理解电路的用途，只根据代码描述的逻辑关系做等价变换。

真实的芯片设计里，综合的目标是代工厂提供的标准单元库（standard cell library），每个单元的面积和延迟都已知，综合之后还要布局布线，并做静态时序分析；目标是 FPGA 时，逻辑被映射到查找表和触发器上。

## 常见错误与编码规范

前面提到，组合逻辑的 always 块必须在每一条执行路径上都给输出赋值。下面这段代码漏掉了 op 等于 3 的情形：

```verilog
// 这是一个反例。op 为 3 时 y 没有被赋值，电路只能让 y 保持原值，于是综合出锁存器。
module latch_bad (
  input      [1:0] op,
  input      [7:0] a,
  input      [7:0] b,
  output reg [7:0] y
);
  always @* begin
    if (op == 2'd0)      y = a + b;
    else if (op == 2'd1) y = a - b;
    else if (op == 2'd2) y = a & b;
  end
endmodule
```

op 等于 3 时没有任何语句给 y 赋值，按 Verilog 的语义，y 要保持上一次的值。可是这个块描述的是组合逻辑，没有时钟，要“保持”，只能用“时序逻辑与状态机”里的 D 锁存器：op 不等于 3 时锁存器透明，y 跟随组合逻辑的结果；op 等于 3 时锁存器关闭，y 保持关闭前的值。

![latch_bad.v 综合出的电路。组合逻辑后面多出了一组 D 锁存器（蓝色），它的使能由 op 是否等于 3 决定。](fig/latch.svg){width=64%}

Verilator 的 `-Wall` 检查会指出这个问题：

```text
%Warning-LATCH: latch_bad.v:8:3: Latch inferred for signal 'y' (not all control paths of combinational always assign a value)
```

Yosys 的综合结果也印证了这一点，统计里出现了 8 个锁存器单元，y 的每一位一个：

```text
=== latch_bad ===
     $_DLATCH_N_                     8
```

锁存器本身不是错误，但意外出现的锁存器几乎总是错误。它让本该是组合逻辑的电路有了记忆，仿真时 op 取 3 的那一刻还看不出问题，到了硬件上，结果却取决于 op 变化之前的历史；锁存器的透明特性还会让静态时序分析变得复杂。改正的办法是在最后加一个 `else`，让每条路径都有赋值，`latch_good.v` 综合之后就没有锁存器：

```verilog
  always @* begin
    if (op == 2'd0)      y = a + b;
    else if (op == 2'd1) y = a - b;
    else if (op == 2'd2) y = a & b;
    else                 y = 8'd0;
  end
```

`case` 语句漏掉一部分取值又没有 `default`，是同一个错误的另一种形式。`latch_bad_case.v` 就是这样，Verilator 对它给出 `CASEINCOMPLETE` 警告，Yosys 同样综合出 8 个锁存器。另一种常用的办法是在 always 块的开头先给输出赋一个默认值，后面的分支再按需要覆盖它。

把本小节遇到的问题归纳起来，可以得到几条编码规范，本小节的代码都遵守它们：

- 组合逻辑用 `assign` 或 `always @*` 描述，always 块里只用阻塞赋值 `=`，并且在每条路径上给每个输出赋值。
- 时序逻辑用 `always @(posedge clk)` 描述，块里只用非阻塞赋值 `<=`。
- 每个变量只在一个 always 块里赋值。
- `initial`、延时 `#` 和 `$display` 这类写法只用在测试平台里，不用在要综合的模块里。
- 用 Verilator 的 `-Wall` 检查全部代码，并且做到没有警告。

## 硬件构造语言

Verilog 诞生于 1984 年，它的许多规则，例如 `reg` 不等于寄存器、阻塞与非阻塞赋值、意外的锁存器，都源于它最初是一门仿真语言。另一个不便之处是它生成电路的能力很弱。参数只能改变位宽这样的简单属性，要写“一个有 N 个端口、每个端口宽度不同的交叉开关”，就很难用 Verilog 表达。

硬件构造语言（hardware construction language）换了一个思路：用一门通用编程语言写一个程序，程序运行时构造出电路。伯克利的 Chisel 是其中使用最广的一种，它是嵌入在 Scala 里的一套库。下面是用 Chisel 写的同一个 ALU：

```scala
// 用 Chisel 写的 32 位 ALU，功能与 alu.v 相同，按 Chisel 6 的接口写成。
// 本书的测试不编译这个文件，运行它需要 Scala、sbt 和 Chisel。
import chisel3._
import chisel3.util._

class Alu extends Module {
  val io = IO(new Bundle {
    val a  = Input(UInt(32.W))
    val b  = Input(UInt(32.W))
    val op = Input(UInt(4.W))
    val y  = Output(UInt(32.W))
  })

  val sh = io.b(4, 0)                                  // 移位量只取低 5 位
  io.y := MuxLookup(io.op, 0.U(32.W))(Seq(
    0.U -> (io.a + io.b),
    1.U -> (io.a - io.b),
    2.U -> (io.a & io.b),
    3.U -> (io.a | io.b),
    4.U -> (io.a ^ io.b),
    5.U -> (io.a << sh)(31, 0),                        // 左移后位宽变大，截回 32 位
    6.U -> (io.a >> sh),
    7.U -> (io.a.asSInt >> sh).asUInt,                 // 有符号数右移是算术右移
    8.U -> (io.a.asSInt < io.b.asSInt).asUInt,
    9.U -> (io.a < io.b).asUInt
  ))
}

object Main extends App {
  // 展开 Alu，生成 SystemVerilog 文件
  circt.stage.ChiselStage.emitSystemVerilogFile(new Alu)
}
```

`Alu` 是一个 Scala 类，`io` 定义它的端口，`UInt(32.W)` 是 32 位的无符号数。`:=` 把右边的电路连到左边的端口上，`MuxLookup` 按 op 的值从一张表里选出结果，没有匹配时给出默认值 0，所以不会出现意外的锁存器。`asSInt` 和 Verilog 的 `$signed` 一样，把同一组线当作有符号数解释。Chisel 的 `Module` 自带时钟和复位端口，这个 ALU 是组合电路，用不上它们。

这段代码本身不是电路，而是一个生成电路的程序。运行 `Main` 时，`new Alu` 执行类的构造过程，Chisel 库记录下每一个运算和连接，得到一份名为 FIRRTL 的中间表示；然后由 CIRCT 项目的编译器 firtool 做优化，输出 SystemVerilog 文件。生成的文件可以像本小节的 Verilog 一样交给 Verilator 仿真、交给 Yosys 综合。

![从 Chisel 源代码到 Verilog。蓝色的是 Chisel 带来的新步骤，输出的 Alu.sv 可以和本小节的 Verilog 一样交给 Verilator 和 Yosys。虚线框里的步骤本书的测试不运行。](fig/chisel.svg){width=90%}

运行 Chisel 需要 Java 虚拟机、Scala 的构建工具 sbt 和 Chisel 库，本书的测试环境没有安装它们，所以 `test.py` 不编译 `Alu.scala`。这段代码按 Chisel 6 的接口写成，与 `alu.v` 的十种运算一一对应。

因为电路由程序生成，Scala 的循环、函数和类型参数都可以用来构造硬件，例如把一个缓存的大小、相联度和替换策略都做成参数。RISC-V 的 Rocket 和 BOOM 处理器、中国科学院计算技术研究所的香山处理器都是用 Chisel 写的，同类的语言还有基于 Scala 的 SpinalHDL 和基于 Python 的 Amaranth。它们与 Verilog 的关系有点像高级语言与汇编，设计者用更有表达力的语言书写，再由编译器生成 Verilog。

::: 参见
想动手写一遍：中国科学院大学的“一生一芯”计划让学员用 Verilog 或 Chisel 从单周期处理器写起，最终流片；伯克利 CS61C 的 Verilog 教程从结构描述讲起；CS:APP 的网络旁注 ARCH:VLOG 给出了 Y86-64 流水线处理器的 Verilog 实现。
:::

## 参考来源

- Sarah Harris、David Harris：《Digital Design and Computer Architecture: RISC-V Edition》第 4 章 "Hardware Description Languages"，其中讲组合逻辑、时序逻辑、阻塞与非阻塞赋值、意外锁存器和测试平台的各节；第 7 章 "Microarchitecture" 中单周期处理器的 HDL 实现
- 苏黎世联邦理工学院《Digital Design and Computer Architecture》：2024 春 L5 "Verilog for Combinational Circuits"、L8 "Verilog for Sequential Circuits"，以及 "Using Verilog for Testbenches"
- 伯克利 CS61C：J. Wawrzynek，"CS61c: Verilog Tutorial"
- Randal E. Bryant、David R. O'Hallaron：CS:APP3e Web Aside ARCH:VLOG "Verilog Implementation of a Pipelined Y86-64 Processor"
- IEEE Std 1364-2005《IEEE Standard for Verilog Hardware Description Language》第 9 章 "Behavioral modeling" 中关于阻塞与非阻塞过程赋值的部分，第 11 章 "Scheduling semantics"
- Clifford E. Cummings, "Nonblocking Assignments in Verilog Synthesis, Coding Styles That Kill!", SNUG 2000
- Verilator 用户手册中 "Warnings" 一章的 BLKSEQ、CASEINCOMPLETE、LATCH、UNUSED 各条；Yosys 手册中 synth、flatten、abc 命令和内部单元库的说明
- Bachrach et al., "Chisel: Constructing Hardware in a Scala Embedded Language", DAC 2012；Izraelevitz et al., "Reusability is FIRRTL Ground: Hardware Construction Languages, Compiler Frameworks, and Transformations", ICCAD 2017

本小节的图均为本书自绘，源文件在 `fig/` 目录；代码在 `code/` 目录。
