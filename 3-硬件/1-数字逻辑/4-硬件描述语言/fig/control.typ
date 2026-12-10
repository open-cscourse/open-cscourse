// control.v 里的控制存储器。每一行是一个 11 位的控制字 word，按列拆成 9 个控制信号；
// 第一行标出每一位在 word 里的位置。蓝色的一行是 lw 的控制字，正文用它作例子。
#import "lib.typ": *
#show: setup

#let rows = (
  ("7'h33", "00", "0", "0", "1", "0", "1", "00", "0", "0", "add、sub"),
  ("7'h13", "00", "0", "1", "0", "0", "1", "00", "0", "0", "addi"),
  ("7'h03", "00", "0", "1", "0", "0", "1", "01", "0", "0", "lw"),
  ("7'h23", "01", "0", "1", "0", "1", "0", "00", "0", "0", "sw"),
  ("7'h63", "10", "1", "1", "0", "0", "0", "00", "1", "0", "beq"),
  ("7'h6f", "11", "1", "1", "0", "0", "1", "10", "0", "1", "jal"),
  ("default", "00", "0", "0", "0", "0", "0", "00", "0", "0", "其余"),
)
#let heads = ("opcode", "immsel", "asel", "bsel", "alusel", "memrw", "regwen", "wbsel", "branch", "jump", "指令")
#let bits = ("", "10–9", "8", "7", "6", "5", "4", "3–2", "1", "0", "")

#table(
  columns: 11,
  align: center + horizon,
  inset: (x: 5pt, y: 3.5pt),
  stroke: (x, y) => (
    left: if x in (1, 10) { 1pt + ink } else if x > 1 and x < 10 { 0.4pt + ink.lighten(60%) } else { none },
    bottom: if y == 1 { 1pt + ink } else { none },
  ),
  fill: (x, y) => if y == 4 { accent.lighten(85%) } else if x >= 1 and x <= 9 and y >= 2 { luma(248) } else { none },
  ..heads.map(h => mono(h, size: 6.5pt)),
  ..bits.map(b => text(size: 6pt, fill: ink.lighten(30%), b)),
  ..rows.enumerate().map(((i, r)) => r.enumerate().map(((j, c)) => {
    let col = if i == 2 { accent } else { ink }
    if j == 10 { text(size: 7pt, fill: col, c) } else { mono(c, size: 7pt) }
  })).flatten().map(c => if type(c) == content { c } else { c }),
)
