// 有无链接的时空图。纵轴是指令，横轴是周期，两个车道、八个元素时各指令占 4 组。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let m(c) = (end: ">", fill: c, scale: 0.6)
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)
#canvas(length: 0.42cm, {
  import draw: *
  let G = 4
  let ins = (("vle x", "访存", 4), ("vle y", "访存", 4), ("vfmul", "乘法", 3), ("vfadd", "加法", 3), ("vse", "访存", 1))
  let starts = ((0, 4, 8, 15, 22), (0, 4, 4, 8, 11))
  for (p, (title, tot)) in (("不链接：共 27 个周期，浅灰是流水线延迟，深色是逐组产生结果", 27), ("链接：共 16 个周期，后一条指令在前一条的第一组结果出来时就开始", 16)).enumerate() {
    let y0 = -p * 10.5
    content((14.0, y0 + 1.6), text(weight: "bold", fill: if p == 1 { accent } else { ink })[#title])
    for (r, (name, unit, lat)) in ins.enumerate() {
      let s = starts.at(p).at(r)
      let y = y0 - r * 1.2
      content((-0.3, y - 0.5), anchor: "east", text(size: 7pt, raw(name)))
      // 流水线延迟段用浅色，随后 G 个周期逐组产生结果
      rect((s, y - 0.9), (s + lat, y - 0.1), stroke: 0.5pt + ink, fill: luma(240))
      rect((s + lat, y - 0.9), (s + lat + G, y - 0.1), stroke: 0.5pt + ink,
           fill: if p == 1 and r in (2, 3, 4) { accent.lighten(40%) } else if p == 1 { accent.lighten(75%) } else { luma(200) })
    }
    line((0, y0 - 6.2), (28.5, y0 - 6.2), stroke: 0.7pt + ink, mark: m(ink))
    for t in range(0, 29, step: 4) { content((t, y0 - 6.7), text(size: 6pt)[#t]) }
    line((tot, y0 + 0.2), (tot, y0 - 6.0), stroke: (paint: rgb("#C92A2A"), thickness: 0.8pt, dash: "dashed"))
  }
})
