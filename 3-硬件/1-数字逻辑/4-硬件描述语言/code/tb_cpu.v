// 处理器的测试平台。程序从 +prog=文件 读入（每行一个十六进制的机器码），
// 运行 +cycles=个周期，每个周期结束后打印 PC 和 x1 到 x31，最后打印非零的数据存储单元。
module tb_cpu;
  reg         clk, rst;
  wire [31:0] pc, daddr, dwdata, drdata, inst;
  wire        dwe;
  reg  [31:0] imem [0:1023];
  reg  [31:0] dmem [0:1023];

  cpu dut (.clk(clk), .rst(rst), .pc(pc), .inst(inst),
           .daddr(daddr), .dwdata(dwdata), .dwe(dwe), .drdata(drdata));

  // 存储器各 4 KiB，只用地址的第 11 到 2 位按字寻址，其余位不起作用。
  wire [9:0] iindex = pc[11:2];
  wire [9:0] dindex = daddr[11:2];
  wire       unused = &{1'b0, pc[31:12], pc[1:0], daddr[31:12], daddr[1:0]};

  assign inst   = imem[iindex];              // 两块存储器的读口都是组合的
  assign drdata = dmem[dindex];
  always @(posedge clk)
    if (dwe) dmem[dindex] <= dwdata;         // 写口在时钟沿写入

  integer i, cycles;
  reg [1023:0] prog;
  initial begin
    for (i = 0; i < 1024; i = i + 1) begin imem[i] = 32'd0; dmem[i] = 32'd0; end
    for (i = 1; i < 32; i = i + 1) dut.rf.regs[i] = 32'd0;
    if (!$value$plusargs("prog=%s", prog)) $fatal(1, "缺少 +prog");
    if (!$value$plusargs("cycles=%d", cycles)) $fatal(1, "缺少 +cycles");
    $readmemh(prog, imem);

    clk = 0; rst = 0;
    #1 rst = 1; #1 rst = 0;                  // 复位把 PC 清零
    repeat (cycles) begin
      #1 clk = 1; #1 clk = 0;                // 一个时钟周期
      $write("%h", pc);
      for (i = 1; i < 32; i = i + 1) $write(" %h", dut.rf.regs[i]);
      $write("\n");
    end
    for (i = 0; i < 1024; i = i + 1)
      if (dmem[i] != 32'd0) $display("M %0d %h", i * 4, dmem[i]);
    $finish;
  end
endmodule
