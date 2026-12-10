// 一个每周期最多发射 4 条指令的超标量核，在四种线程方案下的发射槽使用情况（示意图）。
// 每一列是一个周期，每一列里的 4 个格子是 4 个发射槽；A、B 表示指令属于哪个线程，空格子是浪费的发射槽。
// 假设线程 A 在第 4、5 个周期等待访存，每个线程每个周期能发射的指令数如下表所示。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let bad = rgb("#C92A2A")
#let ink = rgb("#1F2D3A")
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 7.5pt, fill: ink)

// 每个周期 4 个字符：每个字符是 A、B 或点（空槽）
#let panels = (
  ([单线程超标量], ("AA..", "A...", "AAA.", "....", "....", "AA..", "A...", "AAA.")),
  ([细粒度多线程], ("AA..", "BBB.", "A...", "BB..", "....", "B...", "AAA.", "BB..")),
  ([粗粒度多线程], ("AA..", "A...", "AAA.", "....", "BBB.", "BB..", "B...", "BBBB")),
  ([同时多线程], ("AABB", "ABB.", "AAAB", "BB..", "BBB.", "AAB.", "ABB.", "AAAB")),
)
#let cw = 0.62
#canvas(length: 0.7cm, {
  import draw: *
  for (k, (name, cyc)) in panels.enumerate() {
    let ox = calc.rem(k, 2) * 8.6
    let oy = -calc.quo(k, 2) * 4.6
    let used = cyc.map(c => c.clusters().filter(ch => ch != ".").len()).sum()
    content((ox, oy + 0.3), anchor: "west", text(weight: "bold", name))
    content((ox + 8 * cw + 2.6, oy + 0.3), anchor: "east", text(size: 6.5pt)[发射槽利用率 #calc.round(used / 32 * 100)%])
    for (c, s) in cyc.enumerate() {
      for (r, ch) in s.clusters().enumerate() {
        let x = ox + c * cw
        let y = oy - 0.4 - r * cw
        let fill = if ch == "A" { ink.lighten(35%) } else if ch == "B" { accent } else { white }
        rect((x, y - cw), (x + cw, y), fill: fill, stroke: 0.6pt + luma(160))
        if ch != "." { content((x + cw / 2, y - cw / 2), text(size: 6pt, fill: white, ch)) }
      }
      content((ox + c * cw + cw / 2, oy - 0.4 - 4 * cw - 0.2), text(size: 6pt, fill: luma(100))[#(c + 1)])
    }
    content((ox - 0.15, oy - 0.4 - 2 * cw), anchor: "east", text(size: 6pt, fill: luma(100))[发射槽])
    content((ox + 8 * cw + 0.15, oy - 0.4 - 4 * cw - 0.2), anchor: "west", text(size: 6pt, fill: luma(100))[周期])
  }
})
