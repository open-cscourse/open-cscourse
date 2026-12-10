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
