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
