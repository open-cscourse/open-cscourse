// test.py 怎样把 Verilog 处理器与 3.2.1 的 C 模拟器逐周期比对。
// 上面一行是 3.2.1 已有的 C 模拟器（黑色），下面一行是本小节新加的 Verilator 仿真（蓝色）。
// 两个可执行文件读入同一个程序，各自每个周期打印一行 PC 和 x1 到 x31，test.py 逐行比较。
#import "lib.typ": *
#import "@preview/cetz:0.5.3": canvas
#show: setup

#canvas(length: 0.75cm, {
  import draw: *
  let a = accent
  let small(body) = text(size: 6.5pt, body)
  // C 模拟器
  blk((-1.8, 1.4), (3.6, 2.6), [#mono[trace.c]、#mono[s7.c]\ #small[3.2.1 的 C 模拟器]])
  arr(ink, (3.6, 2.0), (4.4, 2.0))
  blk((4.4, 1.5), (6.8, 2.5), [gcc])
  arr(ink, (6.8, 2.0), (7.6, 2.0))
  blk((7.6, 1.5), (9.8, 2.5), mono[trace], fill: grey)
  // Verilog 处理器
  blk((-1.8, -2.6), (3.6, -1.4), [#mono(size: 6pt)[tb_cpu.v]、#mono(size: 6pt)[cpu.v]\ #mono(size: 6pt)[alu.v]、#mono(size: 6pt)[regfile.v]、#mono(size: 6pt)[control.v]], col: a)
  arr(a, (3.6, -2.0), (4.4, -2.0))
  blk((4.4, -2.7), (6.8, -1.3), [Verilator\ #small[生成 C++ 并编译]], col: a)
  arr(a, (6.8, -2.0), (7.6, -2.0))
  blk((7.6, -2.5), (9.8, -1.5), mono[Vtb_cpu], col: a, fill: grey)
  // 同一个程序
  blk((4.4, -0.5), (6.8, 0.5), small[#mono[asm.py]\ 编码的程序])
  arr(ink, (6.8, 0), (7.6, 0))
  blk((7.6, -0.5), (9.8, 0.5), mono[prog.hex])
  arr(ink, (8.7, 0.5), (8.7, 1.5))
  arr(ink, (8.7, -0.5), (8.7, -1.5))
  // 两份逐周期踪迹
  arr(ink, (9.8, 2.0), (10.8, 2.0))
  blk((10.8, 1.4), (14.4, 2.6), small[每个周期一行\ PC 和 x1 到 x31])
  arr(a, (9.8, -2.0), (10.8, -2.0))
  blk((10.8, -2.6), (14.4, -1.4), small[每个周期一行\ PC 和 x1 到 x31], col: a)
  arr(ink, (14.4, 2.0), (15.6, 2.0), (15.6, 0.6))
  arr(a, (14.4, -2.0), (15.6, -2.0), (15.6, -0.6))
  blk((14.6, -0.6), (16.6, 0.6), [逐行比较])
})
