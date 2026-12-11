// 端侧模型里各层的差异，以及按族各配一个小加速器的做法。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  content((2.6, 5.1), strong(small[同一个模型里各层差得很远]))
  line((0.8, 1.0), (5.0, 1.0), stroke: 0.7pt + ink, mark: arrow(ink))
  line((0.8, 1.0), (0.8, 4.5), stroke: 0.7pt + ink, mark: arrow(ink))
  content((5.0, 0.85), anchor: "north-east", text(size: 5.5pt)[参数足迹])
  content((0.7, 4.5), anchor: "south-west", text(size: 5.5pt)[每字节运算次数])
  let comp = ((1.25, 3.9), (1.5, 3.5), (1.15, 3.3), (1.75, 3.8), (1.45, 4.1), (1.9, 3.4))
  let data = ((3.4, 1.6), (3.9, 1.4), (4.3, 1.75), (3.6, 2.1), (4.1, 1.3), (4.5, 1.55))
  for (x, y) in comp { circle((x, y), radius: 0.09, fill: accent, stroke: none) }
  for (x, y) in data { circle((x, y), radius: 0.09, fill: warn, stroke: none) }
  circle((1.5, 3.7), radius: 0.68, stroke: (dash: "dashed", paint: accent, thickness: 0.6pt))
  circle((4.0, 1.65), radius: 0.75, stroke: (dash: "dashed", paint: warn, thickness: 0.6pt))
  content((2.3, 3.7), anchor: "west", text(size: 5.5pt, fill: accent.darken(20%))[运算密集的一族])
  content((4.0, 2.5), anchor: "south", text(size: 5.5pt, fill: warn.darken(10%))[数据密集的一族])
  // 右：两种加速器
  let bx = 6.2
  content((bx + 3.0, 5.1), strong(small[一族配一个加速器]))
  rect((bx, 2.6), (bx + 2.8, 4.5), radius: 0.12, stroke: 0.9pt + accent, fill: accent.lighten(95%))
  content((bx + 1.4, 4.35), anchor: "north", text(size: 5.5pt, fill: accent.darken(20%))[运算密集的一族])
  for r in range(4) {
    for c in range(4) {
      rect((bx + 0.5 + c * 0.32, 3.0 + r * 0.26), (bx + 0.5 + c * 0.32 + 0.26, 3.0 + r * 0.26 + 0.2),
        fill: accent.lighten(60%), stroke: 0.35pt + accent)
    }
  }
  content((bx + 2.1, 3.5), text(size: 5pt)[小而快\ 的阵列])
  content((bx + 1.4, 2.75), anchor: "north", text(size: 5pt)[带参数缓冲])
  rect((bx + 3.2, 2.6), (bx + 6.0, 4.5), radius: 0.12, stroke: 0.9pt + warn, fill: warn.lighten(95%))
  content((bx + 4.6, 4.35), anchor: "north", text(size: 5.5pt, fill: warn.darken(10%))[数据密集的一族])
  for r in range(2) {
    for c in range(2) {
      rect((bx + 3.7 + c * 0.32, 3.3 + r * 0.26), (bx + 3.7 + c * 0.32 + 0.26, 3.3 + r * 0.26 + 0.2),
        fill: warn.lighten(60%), stroke: 0.35pt + warn)
    }
  }
  content((bx + 5.1, 3.5), text(size: 5pt)[小阵列\ 靠近存储])
  content((bx + 4.6, 2.9), anchor: "north", text(size: 5pt)[带宽很高，不设参数缓冲])
  content((bx + 3.0, 2.1), anchor: "north",
    text(size: 5.5pt)[运行时按层把任务送到对应的加速器上])
})
