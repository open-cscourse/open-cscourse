// 从 Chisel 源代码到 Verilog。Alu.scala 是一个普通的 Scala 程序，运行它时 Chisel 库把电路展开成
// FIRRTL 中间表示，再由 CIRCT 的 firtool 输出 SystemVerilog。蓝色的是 Chisel 带来的新步骤，
// 输出的 Alu.sv 可以和本小节的 Verilog 一样交给 Verilator 和 Yosys。虚线框里的步骤本书的测试不运行。
#import "lib.typ": *
#import "@preview/cetz:0.5.3": canvas
#show: setup

#canvas(length: 0.75cm, {
  import draw: *
  let a = accent
  let small(body) = text(size: 6.5pt, body)
  rect((-0.4, -1.5), (13.4, 1.6), radius: 0.15, stroke: (paint: ink.lighten(40%), thickness: 0.8pt, dash: "dashed"))
  lab((13.4, 1.6), [本书的测试不运行这些步骤], anchor: "south-east", size: 6.5pt, col: ink.lighten(30%))
  blk((0, -0.6), (2.4, 0.6), mono[Alu.scala], col: a)
  arr(a, (2.4, 0), (3.2, 0))
  blk((3.2, -0.9), (6.8, 0.9), [Scala 编译并运行\ #small[Chisel 库展开电路]], col: a)
  arr(a, (6.8, 0), (7.6, 0))
  blk((7.6, -0.6), (9.6, 0.6), [FIRRTL], col: a)
  arr(a, (9.6, 0), (10.4, 0))
  blk((10.4, -0.9), (13.0, 0.9), [firtool\ #small[CIRCT 编译器]], col: a)
  arr(a, (13.0, 0), (14.2, 0))
  blk((14.2, -0.6), (16.2, 0.6), mono[Alu.sv])
  arr(ink, (16.2, 0), (17.0, 0))
  blk((17.0, -0.9), (19.6, 0.9), [Verilator\ Yosys])
})
