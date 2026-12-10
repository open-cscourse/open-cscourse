// 用非阻塞赋值交换两个寄存器。
module swap_nb (
  input             clk,
  input             load,
  input      [7:0]  a_in,
  input      [7:0]  b_in,
  output reg [7:0]  a,
  output reg [7:0]  b
);
  always @(posedge clk) begin
    if (load) begin
      a <= a_in;
      b <= b_in;
    end else begin
      a <= b;                      // 两个右边都在时钟沿之前的旧值上求值，
      b <= a;                      // 然后两个寄存器同时更新，于是两者互换
    end
  end
endmodule
