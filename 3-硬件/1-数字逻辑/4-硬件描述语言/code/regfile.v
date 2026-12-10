// 用时序逻辑的写法实现的寄存器堆，有两个读口和一个写口。
module regfile (
  input         clk,
  input         we,
  input  [4:0]  rs1,
  input  [4:0]  rs2,
  input  [4:0]  rd,
  input  [31:0] wdata,
  output [31:0] rdata1,
  output [31:0] rdata2
);
  reg [31:0] regs [1:31];                    // x0 没有存储单元

  // 读口是组合逻辑，没有时钟；读 x0 得到常数 0。
  assign rdata1 = (rs1 == 5'd0) ? 32'd0 : regs[rs1];
  assign rdata2 = (rs2 == 5'd0) ? 32'd0 : regs[rs2];

  // 写口只在时钟上升沿起作用；写 x0 被忽略。
  always @(posedge clk) begin
    if (we && rd != 5'd0)
      regs[rd] <= wdata;
  end
endmodule
