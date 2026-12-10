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
