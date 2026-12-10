// 计算机 = 状态 + 组合逻辑。组合逻辑读入当前状态，算出下一状态；时钟沿到来时状态被改写。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)
#canvas(length: 0.75cm, {
  import draw: *
  let m(c) = (end: ">", fill: c, scale: 0.6)
  // 两个外层大框
  rect((0, 0), (4.4, 6.6), radius: 0.2, stroke: 1.4pt + ink, fill: luma(240))
  content((2.2, 6.25), text(weight: "bold")[状态（时序电路）])
  rect((7.6, 0), (17.4, 6.6), radius: 0.2, stroke: 1.4pt + accent, fill: accent.lighten(92%))
  content((12.5, 6.25), text(weight: "bold", fill: accent)[组合逻辑])
  // 状态元件
  let elems = ((5.0, [PC], [PC 的值], [新的 PC]),
               (3.1, [寄存器堆], [寄存器的值], [要写的寄存器]),
               (1.2, [内存], [内存的值], [要写的内存]))
  for (y, name, outl, inl) in elems {
    rect((0.6, y - 0.55), (3.8, y + 0.55), radius: 0.12, stroke: 1pt + ink, fill: white)
    content((2.2, y), name)
    line((3.8, y + 0.25), (7.6, y + 0.25), stroke: 0.9pt + ink, mark: m(ink))
    content((5.7, y + 0.25), text(size: 6.5pt, outl), anchor: "south", padding: 0.06)
    line((7.6, y - 0.25), (3.8, y - 0.25), stroke: 0.9pt + accent, mark: m(accent))
    content((5.7, y - 0.25), text(size: 6.5pt, fill: accent, inl), anchor: "north", padding: 0.06)
  }
  // 时钟
  line((2.2, -0.9), (2.2, 0), stroke: 0.9pt + ink, mark: m(ink))
  content((2.35, -0.55), anchor: "west", text(size: 6.5pt)[每个时钟上升沿，所有状态同时改写])
  // 组合逻辑内部，粗略画
  let blk(x, body) = {
    rect((x, 2.5), (x + 1.9, 3.7), radius: 0.12, stroke: 0.8pt + accent, fill: white)
    content((x + 0.95, 3.1), align(center, text(size: 7pt, body)))
  }
  blk(8.0, [取出\ PC 处的指令])
  blk(10.4, [译码，\ 判断指令类别])
  blk(12.8, [运算])
  blk(15.2, [算出\ 下一状态])
  for x in (9.9, 12.3, 14.7) { line((x, 3.1), (x + 0.5, 3.1), stroke: 0.8pt + accent, mark: m(accent)) }
  content((12.5, 1.3), text(size: 6.5pt, fill: accent.darken(10%))[组合逻辑没有记忆，输出只取决于此刻的输入])
})
