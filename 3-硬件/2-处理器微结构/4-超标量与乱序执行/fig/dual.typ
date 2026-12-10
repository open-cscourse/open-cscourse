// 双发射顺序流水线的结构图。蓝色是相对单发射流水线新增的部分：发射逻辑与第二个发射槽。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 7.5pt, fill: ink)

#canvas(length: 0.6cm, {
  import draw: *
  let arr(c, ..pts) = line(..pts, stroke: 0.9pt + c, mark: (end: ">", fill: c, scale: 0.6))
  let bx(a, b, body, c: ink, fill: luma(245), sw: 0.8pt) = {
    rect(a, b, radius: 0.12, stroke: sw + c, fill: fill)
    content((a, 50%, b), align(center, body))
  }
  let small(body) = text(size: 6pt, body)

  // 指令存储器与取指
  bx((0, 9.2), (3.2, 10.8), [指令存储器], fill: luma(235))
  bx((0, 5.0), (3.2, 7.0), [取指\ #small[每周期取 2 条]])
  arr(ink, (1.6, 9.2), (1.6, 7.0))
  content((1.8, 8.1), anchor: "west", small[2 条指令])
  // 取指队列
  bx((4.4, 5.0), (7.6, 7.0), [取指队列])
  arr(ink, (3.2, 6.0), (4.4, 6.0))
  // 指令窗口：只有最前面两条会被考虑
  content((10.4, 8.9), [译码后的\ 指令窗口])
  for i in range(4) {
    let y = 7.8 - i * 1.1
    rect((8.8, y - 1.1), (12.0, y), stroke: if i < 2 { 1.2pt + ink } else { 0.6pt + luma(150) },
      fill: if i < 2 { white } else { luma(238) })
  }
  content((10.4, 2.7), align(center, small[只有最前面两条\ 会被考虑]))
  arr(ink, (7.6, 6.0), (8.8, 6.0))
  // 发射逻辑（新增）
  bx((14.2, 4.7), (17.8, 7.3), [*发射逻辑*], c: accent, fill: accent.lighten(88%), sw: 1.6pt)
  arr(ink, (12.0, 7.25), (14.2, 6.6))
  arr(ink, (12.0, 6.15), (14.2, 5.4))
  // 条件说明
  content((13.2, 8.0), anchor: "south-west", std.box(width: 5.6cm, align(left, text(size: 6.5pt, fill: accent)[
    必须按程序顺序发射。\
    两条指令的源寄存器和目的寄存器都要已经算出，且没有未完成的写。\
    每个周期最多一条访存指令、一条乘法指令。
  ])))
  // 发射槽
  bx((19.2, 6.5), (21.7, 7.7), [槽 0], fill: white)
  bx((19.2, 4.3), (21.7, 5.5), [槽 1], c: accent, fill: accent.lighten(88%), sw: 1.6pt)
  arr(ink, (17.8, 7.1), (19.2, 7.1))
  arr(accent, (17.8, 4.9), (19.2, 4.9))
  // 执行单元
  rect((23.4, 2.6), (30.0, 9.0), radius: 0.15, stroke: 0.8pt + ink, fill: white)
  content((26.7, 9.5), [执行单元])
  let units = (([整数 ALU\ #small[1 周期]], 7.5), ([整数 ALU\ #small[1 周期]], 6.0), ([乘法器\ #small[4 周期]], 4.5), ([访存单元\ #small[lw 3 周期]], 3.0))
  for (t, y) in units { bx((23.9, y), (29.5, y + 1.2), t) }
  arr(ink, (21.7, 7.1), (23.4, 7.1))
  arr(accent, (21.7, 4.9), (23.4, 4.9))
  // 寄存器堆
  bx((23.4, -1.0), (30.0, 0.9), [寄存器堆\ #small[4 个读口，2 个写口]], fill: luma(235))
  arr(ink, (25.0, 0.9), (25.0, 2.6))
  content((24.8, 1.75), anchor: "east", small[读出源操作数])
  arr(ink, (28.4, 2.6), (28.4, 0.9))
  content((28.6, 1.75), anchor: "west", small[写回结果])
})
