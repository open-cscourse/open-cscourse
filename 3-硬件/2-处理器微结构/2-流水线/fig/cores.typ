// 本节的流水线与几个开源顺序处理器核的流水线划分。各级名称取自各个核自己的文档。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)
#let cores = (
  ([本节的流水线], ([取指], [译码], [执行], [访存], [写回]), 5),
  ([Rocket], ([取指], [译码], [执行], [访存], [写回]), 5),
  ([CVA6], ([PC 生成], [取指], [译码], [发射], [执行], [提交]), 6),
  ([Ibex], ([取指], [译码与执行], text(size: 6.5pt)[可选的写回]), 3),
)
#canvas(length: 0.6cm, {
  import draw: *
  let w = 2.6
  for (i, (name, stages, n)) in cores.enumerate() {
    let y = -i * 1.4
    content((-0.3, y), anchor: "east", text(weight: "bold", name))
    for (k, s) in stages.enumerate() {
      let wide = if name == [Ibex] and k == 1 { 2 } else { 1 }
      let x = if name == [Ibex] and k == 2 { 3 * w } else { k * w }
      rect((x, y - 0.45), (x + w * wide - 0.1, y + 0.45), radius: 0.1,
        fill: if i == 0 { accent.lighten(80%) } else { luma(238) }, stroke: 0.8pt + (if i == 0 { accent } else { ink }))
      content((x + (w * wide - 0.1) / 2, y), s)
    }
  }
})
