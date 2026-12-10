// 把非阻塞赋值换成阻塞赋值，交换就做不成了。
module swap_blk (
  input             clk,
  input             load,
  input      [7:0]  a_in,
  input      [7:0]  b_in,
  output reg [7:0]  a,
  output reg [7:0]  b
);
  always @(posedge clk) begin
    if (load) begin
      a = a_in;
      b = b_in;
    end else begin
      a = b;                       // a 立刻变成 b
      b = a;                       // 这里读到的已经是新的 a，也就是 b 自己
    end
  end
endmodule
