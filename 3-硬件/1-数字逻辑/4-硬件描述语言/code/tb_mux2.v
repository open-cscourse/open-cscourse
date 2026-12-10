// 穷举测试两种写法的 mux2，要求它们对所有输入都给出正确的输出。
module tb_mux2;
  reg  a, b, s;
  wire y_gates, y_assign;
  mux2_gates g (.a(a), .b(b), .s(s), .y(y_gates));
  mux2       m (.a(a), .b(b), .s(s), .y(y_assign));

  integer i, errors;
  initial begin
    errors = 0;
    for (i = 0; i < 8; i = i + 1) begin
      {s, b, a} = i[2:0];
      #1;
      if (y_gates !== (s ? b : a) || y_assign !== (s ? b : a)) errors = errors + 1;
    end
    $display("mux2 errors=%0d", errors);
    $finish;
  end
endmodule
