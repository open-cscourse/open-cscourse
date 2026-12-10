// 另一种常见的失误是 case 语句既没有覆盖 op 的全部取值，也没有 default。
module latch_bad_case (
  input      [1:0] op,
  input      [7:0] a,
  input      [7:0] b,
  output reg [7:0] y
);
  always @* begin
    case (op)
      2'd0: y = a + b;
      2'd1: y = a - b;
      2'd2: y = a & b;
    endcase
  end
endmodule
