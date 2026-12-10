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
#let frontier(body) = callout("前沿", rgb("#6741D9"), body)
#let seealso(body) = callout("参见", rgb("#495057"), body)
#let caution(body) = callout("注意", rgb("#C92A2A"), body)

// 表格：表头加底色，只画横线。书和幻灯片共用。
#let styled-tables(body) = {
  set table(stroke: (x, y) => (top: if y == 0 { 1pt + ink } else { 0.4pt + gray.lighten(30%) },
    bottom: 0.4pt + gray.lighten(30%)), fill: (x, y) => if y == 0 { accent.lighten(88%) })
  show table: set par(justify: false)
  body
}
