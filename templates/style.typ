// OPEN CSCOURSE 的共用样式：书和幻灯片都从这里取配色、字体和提示框。
#import "@preview/cetz:0.5.3"

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let sans = ("Fira Sans", "Noto Sans CJK SC")
#let serif = ("Libertinus Serif", "Noto Serif CJK SC")
#let mono = ("JetBrains Mono", "Noto Sans Mono CJK SC")

// 提示框。markdown 里写成 ::: 要点 / ::: 前沿 / ::: 参见 / ::: 注意 的 fenced div，
// 由 templates/callouts.lua 转成下面的函数调用。
#let callout(title, color, body) = block(
  width: 100%, inset: (x: 0.9em, y: 0.7em), radius: 3pt, breakable: true,
  fill: color.lighten(90%), stroke: (left: 3pt + color),
  {
    set par(first-line-indent: 0pt)
    text(font: sans, weight: "bold", fill: color.darken(10%), title)
    h(0.5em)
    body
  })
#let keypoint(body) = callout("要点", accent, body)
#let tip(body) = callout("小贴士", rgb("#2B8A3E"), body)
#let frontier(body) = callout("前沿", rgb("#6741D9"), body)
#let seealso(body) = callout("参见", ink, body)
#let caution(body) = callout("注意", rgb("#C92A2A"), body)

// 表格：表头加底色，只画横线。书和幻灯片共用。
#let styled-tables(body) = {
  set table(stroke: (x, y) => (top: if y == 0 { 1pt + ink } else { 0.4pt + gray.lighten(30%) },
    bottom: 0.4pt + gray.lighten(30%)), fill: (x, y) => if y == 0 { accent.lighten(88%) })
  show table: set par(justify: false)
  body
}

// 幻灯片的两栏与上下排版（由 callouts.lua 的 .并排 / .上下 div 生成）。
// 整体高度固定为版心的 76%；代码一栏的内容按格子大小整体缩放，保证放得下。
#let fit-in(w, h, body) = {
  let m = measure(body)
  if m.width == 0pt or m.height == 0pt { return body }
  let k = calc.min(1, w / m.width, h / m.height)
  scale(k * 100%, reflow: true, body)
}
#let sidebyside(left: 50%, a, b) = block(height: 76%, width: 100%, layout(size => {
  let gap = 1.2em.to-absolute()
  let wa = if type(left) == ratio { size.width * left } else { left }
  let wb = size.width - wa - gap
  grid(columns: (wa, wb), column-gutter: gap, align: horizon,
    align(center, a), fit-in(wb, size.height, b))
}))
#let stacked(top: auto, a, b) = block(height: 76%, width: 100%, layout(size => {
  let gap = 0.5em.to-absolute()
  let ha = measure(block(width: size.width, align(center, a))).height
  let hb = size.height - ha - gap
  stack(spacing: gap, align(center, a), align(center, fit-in(size.width, hb, b)))
}))
