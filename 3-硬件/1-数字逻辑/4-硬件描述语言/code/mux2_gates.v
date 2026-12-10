// 写成门级网表的二选一多路选择器。每个 not、and、or 是一个门的实例，
// 括号里第一项是输出，其余是输入。线的名字与网表里的相同。
module mux2_gates (
  input  a,
  input  b,
  input  s,
  output y
);
  wire ns, t0, t1;
  not g0 (ns, s);
  and g1 (t0, ns, a);
  and g2 (t1, s, b);
  or  g3 (y, t0, t1);
endmodule
