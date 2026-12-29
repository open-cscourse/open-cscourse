#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 3.85), (17.2, 8.15), radius: 0.14, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((8.6, 7.72), anchor: "center", [同步寄存器传输级电路范式])

  boxnode(draw, (0.5, 5.15), (4.6, 7.15),
    [源触发器组\ #small[`always_ff <=`\ 上升沿采样]],
    bg: accent.lighten(90%), c: accent)

  boxnode(draw, (5.7, 5.15), (11.5, 7.15),
    [无环组合逻辑云\ #small[`always_comb =`\ 算术与多路网]],
    bg: white, c: ink)

  boxnode(draw, (12.6, 5.15), (16.7, 7.15),
    [目的触发器组\ #small[`always_ff <=`\ 下一拍锁存]],
    bg: okcol.lighten(90%), c: okcol)

  line((4.6, 6.15), (5.7, 6.15), stroke: 0.85pt + accent, mark: arrow(accent))
  line((11.5, 6.15), (12.6, 6.15), stroke: 0.85pt + okcol, mark: arrow(okcol))

  line((1.2, 4.35), (15.6, 4.35), stroke: 0.85pt + accent)
  line((2.55, 4.35), (2.55, 5.15), stroke: 0.85pt + accent, mark: arrow(accent))
  line((14.65, 4.35), (14.65, 5.15), stroke: 0.85pt + accent, mark: arrow(accent))
  content((8.6, 4.58), anchor: "center", tiny[同源时钟 `clk` 同步驱动，组合延迟须小于周期减建立时间])

  rect((0, 0.15), (17.2, 3.45), radius: 0.14, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((8.6, 3.05), anchor: "center", [扩展最高位折返指针的同步队列])

  boxnode(draw, (0.5, 0.55), (5.9, 2.55),
    [`n+1` 位读写指针\ #small[最高位记折返奇偶\ 低 `n` 位寻址槽位]],
    bg: white, c: accent)

  boxnode(draw, (6.4, 0.55), (11.5, 2.55),
    [空态判定\ #small[`wptr == rptr`\ 同圈追平]],
    bg: accent.lighten(90%), c: accent)

  boxnode(draw, (12.0, 0.55), (16.7, 2.55),
    [满态判定\ #small[高位异且低位同\ 写超读整一圈]],
    bg: okcol.lighten(90%), c: okcol)
})
