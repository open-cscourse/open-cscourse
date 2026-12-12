// mcause 的编码，以及两类陷入在来源上的区别。编号取自 RISC-V 特权架构规范。
#import "common.typ": *
#show: base
#let tab(..rows) = {
  set text(size: 6.5pt)
  grid(columns: (1.5cm, auto), row-gutter: 3pt, column-gutter: 2pt, ..rows)
}
#canvas(length: 1cm, {
  import draw: *
  fields(draw, 1.5, 5.0, 9.0, 0.6, ((1, [], true), (31, [原因编号])))
  content((1.35, 5.3), anchor: "east", small[mcause])
  content((1.64, 4.92), anchor: "north", text(fill: accent, small[中断位]))
  content((1.5, 4.42), anchor: "north-west", small[
    最高位是 1 表示这次陷入由中断引起，是 0 表示由当前这条指令引起，两栏的编号各编各的])

  rect((0, 0.15), (6.3, 4.15), radius: 0.1, stroke: 0.8pt + ink, fill: grey)
  content((0.2, 3.95), anchor: "north-west", small[*异常*，由当前这条指令引起])
  content((0.2, 3.45), anchor: "north-west", tab(
    [0], [指令地址未对齐], [1], [取指访问故障],
    [2], [非法指令], [3], [断点，由 ebreak 引起],
    [4 与 6], [读、写的地址未对齐], [5 与 7], [读、写的访问故障],
    [8、9、11], [来自用户、监管、机器模式的环境调用],
    [12、13、15], [取指、读、写时的缺页]))

  rect((6.7, 0.15), (13.0, 4.15), radius: 0.1, stroke: 1pt + accent, fill: accent.lighten(92%))
  content((6.9, 3.95), anchor: "north-west", text(fill: accent, small[*中断*，由外部事件引起]))
  content((6.9, 3.45), anchor: "north-west", tab(
    [1], [监管模式软件中断], [3], [机器模式软件中断],
    [5], [监管模式计时器中断], [7], [机器模式计时器中断],
    [9], [监管模式外部中断], [11], [机器模式外部中断]))
  content((6.9, 1.25), anchor: "north-west", box(width: 5.9cm, text(size: 6.5pt)[
    挂起位在 mip 里，使能位在 mie 里，还要 mstatus 的 MIE 为 1，三者同时成立才会被接受。]))
})
