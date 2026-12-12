// 陷入与返回时硬件自己做的事，以及 mstatus 里那两组保存位的用处。
#import "common.typ": *
#show: base
#let lst(body) = box(width: 5.8cm, {
  set text(size: 6.5pt)
  set enum(numbering: "1.", body-indent: 3pt, spacing: 3pt)
  body
})
#canvas(length: 1cm, {
  import draw: *
  // mstatus 里用得到的几位
  content((2.65, 3.3), anchor: "east", small[mstatus])
  let cell(a, b, body, new) = {
    rect((a, 3.0), (b, 3.6), stroke: 0.8pt + if new { accent } else { ink },
      fill: if new { accent.lighten(88%) } else { grey })
    content(((a + b) / 2, 3.3), align(center, small(body)))
  }
  for (a, b) in ((2.8, 3.3), (4.6, 5.1), (6.4, 6.9), (8.2, 8.7)) { cell(a, b, […], false) }
  cell(3.3, 4.6, [MPP\ 12:11], true)
  cell(5.1, 6.4, [MPIE\ 7], true)
  cell(6.9, 8.2, [MIE\ 3], false)
  content((3.95, 3.72), anchor: "south", text(fill: accent, small[MPP 同样记下陷入之前的特权级]))

  line((7.55, 3.6), (7.55, 4.1), (5.75, 4.1), (5.75, 3.6), stroke: 0.9pt + accent,
    mark: arrow(accent))
  content((6.65, 4.15), anchor: "south", text(fill: accent, small[陷入时把 MIE 存进 MPIE]))
  line((5.75, 3.0), (5.75, 2.6), (7.55, 2.6), (7.55, 3.0), stroke: 0.9pt + accent,
    mark: arrow(accent))
  content((6.65, 2.52), anchor: "north", text(fill: accent, small[mret 时把 MPIE 送回 MIE]))

  // 陷入与返回各做哪些事
  rect((0, -0.6), (6.2, 2.2), radius: 0.1, stroke: 0.8pt + ink, fill: grey)
  content((0.2, 2.02), anchor: "north-west", small[*接受一次陷入时，硬件自己做这五件事*])
  content((0.2, 1.65), anchor: "north-west", lst[
    + 把出事的那条指令的地址写进 mepc。
    + 把出事的原因写进 mcause。
    + 把 MIE 存进 MPIE，再把 MIE 清零。
    + 把当前的特权级存进 MPP，再升到处理这次陷入的那一级，本机只有机器模式。
    + 把 PC 换成 mtvec 指出的入口地址。
  ])
  rect((6.6, -0.6), (12.8, 2.2), radius: 0.1, stroke: 0.8pt + ink, fill: grey)
  content((6.8, 2.02), anchor: "north-west", small[*执行 mret 时，硬件自己做这三件事*])
  content((6.8, 1.65), anchor: "north-west", lst[
    + 把 MPIE 送回 MIE，再把 MPIE 置成 1。
    + 把 MPP 指出的特权级恢复成当前特权级。
    + 把 PC 换成 mepc，回到被打断的地方。
  ])
  content((6.8, 0.75), anchor: "north-west", box(width: 5.8cm, text(size: 6.5pt)[
    通用寄存器一个也没有保存，那是处理程序自己的事，它必须先把要用到的寄存器存进内存。]))
})
