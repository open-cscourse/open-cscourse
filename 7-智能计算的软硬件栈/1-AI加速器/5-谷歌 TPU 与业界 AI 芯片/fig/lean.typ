// 极简核把硬件里所有“为平均情况服务”的部件都去掉，换来面积、功耗与可预测的时延，
// 代价是编译器必须算准每一拍。左边是面积的去向，右边是同一段程序在两类机器上的时序。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左边：面积构成
  let bar(x, segs, name) = {
    let y = 0.0
    for (h, col, lab) in segs {
      rect((x, y), (x + 1.2, y + h), fill: col, stroke: 0.4pt + ink)
      if lab != none { content((x + 0.6, y + h / 2), text(size: 5.5pt, lab)) }
      y = y + h
    }
    content((x + 0.6, -0.15), anchor: "north", small(name))
  }
  bar(0, ((1.0, luma(215), [取指、译码\ 与乱序]), (0.9, luma(235), [缓存与\ 一致性]),
    (0.6, accent.lighten(60%), [运算])), [通用处理器核])
  bar(2.0, ((0.25, luma(215), none), (0.5, accent.lighten(85%), [便笺]),
    (1.75, accent.lighten(40%), [运算])), [极简核])
  content((1.6, 1.1), anchor: "center", text(size: 10pt, fill: accent)[→])
  // 右边：两条时序
  let x0 = 6.3
  let u = 0.042
  let row(y, name, segs) = {
    content((x0 - 0.15, y + 0.21), anchor: "east", small(name))
    for (a, b, col, lab) in segs {
      rect((x0 + a * u, y), (x0 + b * u, y + 0.42), fill: col, stroke: 0.35pt + ink)
      if lab != none { content((x0 + (a + b) / 2 * u, y + 0.21), text(size: 5.5pt, lab)) }
    }
  }
  row(1.85, [编译器排好的时序], ((0, 30, accent.lighten(70%), [搬运]),
    (30, 100, accent.lighten(40%), [计算]), (100, 130, accent.lighten(70%), [搬运])))
  row(1.0, [数据晚到之后], ((0, 45, warn.lighten(55%), [搬运]),
    (45, 115, accent.lighten(40%), [计算]), (115, 145, accent.lighten(70%), [搬运])))
  line((x0 + 130 * u, 0.85), (x0 + 130 * u, 2.4),
    stroke: (paint: luma(140), thickness: 0.6pt, dash: "dashed"))
  line((x0 + 130 * u, 0.78), (x0 + 145 * u, 0.78), stroke: 0.7pt + warn,
    mark: (end: ">", fill: warn, scale: 0.5))
  content((x0 + 137 * u, 0.66), anchor: "north", text(size: 6pt, fill: warn)[
    整条流水线往后推同样多])
  content((0.0, -0.75), anchor: "north-west", small[
    面积从控制换到了运算与便笺，运行时也就没有了任何补救的手段。])
})
