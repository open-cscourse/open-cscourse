// 正确的写法是在最后加上 else，让每条路径都给 y 赋值。
module latch_good (
  input      [1:0] op,
  input      [7:0] a,
  input      [7:0] b,
  output reg [7:0] y
);
  always @* begin
    if (op == 2'd0)      y = a + b;
    else if (op == 2'd1) y = a - b;
    else if (op == 2'd2) y = a & b;
    else                 y = 8'd0;
  end
endmodule
