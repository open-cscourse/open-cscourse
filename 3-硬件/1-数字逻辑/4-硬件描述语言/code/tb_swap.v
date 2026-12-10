// 两种写法的交换电路，加载 3 和 5 之后连续运行 3 个周期，每个周期打印 a 和 b。
module tb_swap;
  reg        clk, load;
  wire [7:0] a1, b1, a2, b2;
  swap_nb  nb  (.clk(clk), .load(load), .a_in(8'd3), .b_in(8'd5), .a(a1), .b(b1));
  swap_blk blk (.clk(clk), .load(load), .a_in(8'd3), .b_in(8'd5), .a(a2), .b(b2));

  integer i;
  initial begin
    clk = 0; load = 1;
    for (i = 0; i < 4; i = i + 1) begin
      #1 clk = 1; #1 clk = 0;
      load = 0;
      $display("%s %0d %0d", "nb ", a1, b1);
      $display("%s %0d %0d", "blk", a2, b2);
    end
    $finish;
  end
endmodule
