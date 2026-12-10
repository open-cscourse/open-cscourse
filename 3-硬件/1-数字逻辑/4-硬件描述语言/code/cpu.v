// 3.2.1 第 7 步的单周期处理器。两块存储器放在模块外面，
// 指令存储器和数据存储器的读口是组合的，数据存储器的写口在时钟沿写入。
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
