// ModRM 与 SIB 的字段划分，以及位移的宽度由哪几个字段决定。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 两个字节的位域
  content((0, 6.3), anchor: "west", small[两个寻址字节各自切成 2、3、3 位])
  fields(draw, 0.0, 5.1, 3.4, 0.55, ((2, [mod], true), (3, [reg]), (3, [r/m], true)))
  content((1.7, 4.9), anchor: "north", small[ModRM])
  fields(draw, 4.6, 5.1, 3.4, 0.55, ((2, [scale]), (3, [index]), (3, [base], true)))
  content((6.3, 4.9), anchor: "north", small[SIB])
  content((8.4, 5.375), anchor: "west", small[
    蓝色的那几个字段决定后面跟几个字节的位移，])
  content((8.4, 5.075), anchor: "west", small[
    reg 要么是第二个操作数，要么是操作码的扩展])

  // 决定位移宽度的几种情形
  let row(y, cond, bytes, note) = {
    content((0.1, y), anchor: "west", mono(cond))
    rect((5.2, y - 0.22), (6.3, y + 0.22), radius: 0.08,
      stroke: 0.8pt + accent, fill: accent.lighten(88%))
    content((5.75, y), align(center, small(bytes)))
    content((6.6, y), anchor: "west", small(note))
  }
  content((0, 4.0), anchor: "west", small[位移有多少字节，完全由这几格决定])
  line((0, 3.75), (13.0, 3.75), stroke: 0.6pt + ink)
  row(3.45, "mod = 11", [0], [两个操作数都在寄存器里，连 SIB 也没有])
  row(3.0, "mod = 00", [0], [寄存器间接寻址，下面两行是它的两个例外])
  row(2.55, "mod = 00, r/m = 101", [4], [64 位模式下这个编码表示相对 RIP 寻址])
  row(2.1, "mod = 00, SIB base = 101", [4], [没有基址寄存器，只有变址与一个 4 字节位移])
  row(1.65, "mod = 01", [1], [基址加一个 1 字节位移，栈上的局部变量多半长这样])
  row(1.2, "mod = 10", [4], [基址加一个 4 字节位移])
  line((0, 0.95), (13.0, 0.95), stroke: 0.6pt + ink)
  content((0, 0.7), anchor: "north-west", box(width: 13.0cm, small[
    另有一条与位移无关却同样要紧的规则，就是 r/m 取 100 时 ModRM 后面必定再跟一个 SIB 字节，
    由它给出比例、变址与基址三样东西，写成 `(%rax,%rcx,4)` 这样的形式。
    这些规则都来自 Intel 规范里的 32 位寻址方式表，64 位模式沿用同一套编码，
    只把 `mod = 00, r/m = 101` 那一格从绝对地址改成了相对 RIP 的地址。]))
})
