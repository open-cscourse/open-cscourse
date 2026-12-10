// 从文件读入每个周期的 rs1 rs2 rd we data，打印这个周期两个读口读到的值。
// 输入的格式与 3.1.3 的 regfile_ref.c 相同，输出的两个数也相同，只是这里补足 8 位十六进制数。
module tb_regfile;
  reg         clk;
  reg         we;
  reg  [4:0]  rs1, rs2, rd;
  reg  [31:0] wdata;
  wire [31:0] rdata1, rdata2;
  regfile dut (.clk(clk), .we(we), .rs1(rs1), .rs2(rs2), .rd(rd),
               .wdata(wdata), .rdata1(rdata1), .rdata2(rdata2));

  integer f, r, i;
  initial begin
    for (i = 1; i < 32; i = i + 1) dut.regs[i] = 32'd0;
    clk = 0;
    f = $fopen("regfile.in", "r");
    r = $fscanf(f, "%d %d %d %d %h\n", rs1, rs2, rd, we, wdata);
    while (r == 5) begin
      #1;
      $display("%h %h", rdata1, rdata2);   // 读口是组合的，写入之前已经读到
      clk = 1; #1; clk = 0; #1;            // 一个时钟周期，写在上升沿发生
      r = $fscanf(f, "%d %d %d %d %h\n", rs1, rs2, rd, we, wdata);
    end
    $finish;
  end
endmodule
