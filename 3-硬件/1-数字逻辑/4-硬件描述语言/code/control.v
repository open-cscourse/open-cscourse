// 控制存储器以 7 位操作码为地址，查出一组控制信号。
// 每一行与 3.2.1 里 s7.c 的 rom 中的一行一一对应，列的顺序也相同；
// 这六行依次是 add 和 sub、addi、lw、sw、beq、jal。
module control (
  input  [6:0] opcode,
  output [1:0] immsel,
  output       asel,
  output       bsel,
  output       alusel,
  output       memrw,
  output       regwen,
  output [1:0] wbsel,
  output       branch,
  output       jump
);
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
endmodule
