// 本小节所有图共用的配色和版式。蓝色（accent）标出这一步新加入的部分，灰色是已有的部分，
// 红色（warn）标出出错或代价很高的那一条路。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let warn = rgb("#C92A2A")
#let good = rgb("#2B8A3E")
#let grey = luma(235)
#let base(body) = {
  set page(width: auto, height: auto, margin: 6pt, fill: white)
  set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 7.5pt, fill: ink)
  body
}
#let arrow(c) = (end: ">", fill: c, scale: 0.6)
#let small(body) = text(size: 6.5pt, body)
#let tiny(body) = text(size: 5.8pt, body)

// 画一个方框：new 为真时用蓝色，否则用灰色
#let unit(draw, a, b, body, new: false, w: 1pt, bg: auto, col: auto) = {
  import draw: *
  let c = if col != auto { col } else if new { accent } else { ink }
  rect(a, b, radius: 0.12, stroke: w + c,
    fill: if bg != auto { bg } else if new { accent.lighten(88%) } else { grey })
  content((a, 50%, b), align(center, body))
}

// 缺页处理的主干：硬件发现表项不合用、陷入内核、查虚存区间、备好页、填表、重执行。
// hi 里给出要用蓝色标出的那几步（0 到 5），其余步骤画成灰色。
#let backbone(draw, hi: (), y: 0) = {
  import draw: *
  let steps = (
    [访存指令\ 虚拟地址],
    [硬件走页表\ 表项无效或\ 权限不足],
    [陷入内核\ 取出错地址\ 与访问类型],
    [在虚存区间里\ 查这个地址\ 合法不合法],
    [备好这一页\ 取页框、填内容],
    [写页表项\ 返回、重执行\ 同一条指令],
  )
  let w = 2.1
  let g = 0.38
  for (i, s) in steps.enumerate() {
    let x = i * (w + g)
    unit(draw, (x, y), (x + w, y + 1.35), small(s), new: hi.contains(i))
    if i > 0 {
      line((x - g, y + 0.675), (x, y + 0.675), stroke: 0.9pt + ink, mark: arrow(ink))
    }
  }
  // 重执行那一步回到第一步
  line((5 * (w + g) + w / 2, y), (5 * (w + g) + w / 2, y - 0.5),
    (w / 2, y - 0.5), (w / 2, y), stroke: 0.9pt + ink, mark: arrow(ink))
}
