// 从文件读入测试向量，每行依次是 a、b、op 和期望的结果（十六进制）。
module tb_alu;
  reg  [31:0] a, b, want;
  reg  [3:0]  op;
  wire [31:0] y;
  alu dut (.a(a), .b(b), .op(op), .y(y));

  integer f, n, errors, r;
  initial begin
    f = $fopen("alu.vec", "r");
    n = 0;
    errors = 0;
    r = $fscanf(f, "%h %h %h %h\n", a, b, op, want);
    while (r == 4) begin
      #1;
      if (y !== want) errors = errors + 1;
      n = n + 1;
      r = $fscanf(f, "%h %h %h %h\n", a, b, op, want);
    end
    $display("alu vectors=%0d errors=%0d", n, errors);
    $finish;
  end
endmodule
