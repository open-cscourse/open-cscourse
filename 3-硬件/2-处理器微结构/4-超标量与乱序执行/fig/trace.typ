// 逐周期流水线视图（数据来自模拟器）。
// 用法：typst compile --root <仓库根> --input name=rob [--input hl=C] trace.typ trace-rob.svg
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let bad = rgb("#C92A2A")
#let ink = rgb("#1F2D3A")
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 7.5pt, fill: ink)
#let name = sys.inputs.at("name", default: "rob")
#let hl = sys.inputs.at("hl", default: "")
#let data = json("trace-" + name + ".json")
#let rows = data.rows.map(r => (r.at(0), r.at(1).clusters()))
// 只画到最后一条指令结束的周期
#let n = calc.max(..rows.map(r => {
  let last = 0
  for (k, c) in r.at(1).enumerate() { if c != " " { last = k + 1 } }
  last
}))
#let labw = 3.4 // 厘米，指令文字区
#let cw = calc.min(0.5, (17.5 - labw) / n) // 格宽，厘米
#let fs = calc.min(7pt, cw * 28.3pt * 0.62)
#let fill-of(c) = if c in hl { accent.lighten(85%) } else if c in ("F", "R", "W", "C") { luma(238) } else if c == "I" { luma(222) } else if c == "X" { luma(205) } else if c == "#" { bad.lighten(75%) } else { white }
#let draw-cell(c, x, y, g) = {
  import draw: *
  let (x0, y0, x1, y1) = (x + g, y + g, x + cw - g, y + cw - g)
  let mx = x + cw / 2
  let my = y + cw / 2
  if c == "." {
    circle((mx, my), radius: cw * 0.07, fill: luma(150), stroke: none)
  } else if c != " " {
    let stroke = if c in hl { 0.7pt + accent } else if c == "C" { 1.1pt + ink } else if c == "#" { 0.6pt + bad } else if c == "E" { 0.8pt + bad } else { 0.4pt + luma(150) }
    rect((x0, y0), (x1, y1), fill: fill-of(c), stroke: stroke)
    let col = if c in hl { accent } else if c in ("#", "E") { bad } else { ink }
    let t = if c == "#" { "×" } else { c }
    content((mx, my), text(size: fs, fill: col, weight: if c == "C" or c == "E" { "bold" } else { "regular" }, t))
  }
}
#canvas(length: 1cm, {
  import draw: *
  let g = 0.02
  for k in range(n) {
    content((labw + k * cw + cw / 2, cw * 0.6), text(size: calc.min(7pt, cw * 28.3pt * 0.6), str(k + 1)))
  }
  for (i, (txt, cs)) in rows.enumerate() {
    let y = -(i + 1) * cw
    content((labw - 0.15, y + cw / 2), anchor: "east", text(font: ("DejaVu Sans Mono", "Noto Sans CJK SC"), size: 6.5pt, raw(txt)))
    for k in range(n) {
      let c = if k < cs.len() { cs.at(k) } else { " " }
      draw-cell(c, labw + k * cw, y, g)
    }
  }
  // 图例
  let ly = -(rows.len() + 1) * cw - 0.45
  let x = 0
  let items = (("F", "取指"), ("R", "重命名"), ("I", "发射"), ("X", "执行"), ("W", "写回"), ("C", "提交"), ("E", "异常处理"), ("#", "被冲刷"), (".", "等待"))
  for (c, d) in items {
    draw-cell(c, x, ly, 0.02)
    content((x + cw + 0.1, ly + cw / 2), anchor: "west", text(size: 7pt, d))
    x += cw + 0.1 + d.clusters().len() * 0.3 + 0.35
  }
})
