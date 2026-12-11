// 第 1 步：向量乘加单元的时间线。上面每条指令都要等前一条的结果回到同一个累加器，
// 下面轮流写几个互不相关的累加器。每周期的乘加次数由 ../code/d1.c 测得。
#import "common.typ": *
#show: base
#let w = 0.52
#let h = 0.4
#canvas(length: 1cm, {
  import draw: *
  let names = ([乘], [加], [加], [加], [加], [累])
  // 画一条指令：从第 c 拍起占住 6 级流水，每级一拍
  let instr(y, c, dim: false) = {
    for s in range(6) {
      rect(((c + s) * w, y), ((c + s) * w + w - 0.04, y + h),
        fill: if dim { luma(238) } else { accent.lighten(78%) },
        stroke: 0.5pt + if dim { luma(170) } else { accent.darken(10%) })
      content(((c + s) * w + (w - 0.04) / 2, y + h / 2), text(size: 5pt, names.at(s)))
    }
  }
  let axis(y) = {
    line((0, y), (15 * w, y), stroke: 0.7pt + ink, mark: arrow(ink))
    for c in range(0, 15, step: 2) {
      line((c * w + w / 2, y), (c * w + w / 2, y - 0.1), stroke: 0.6pt + ink)
      content((c * w + w / 2, y - 0.18), anchor: "north", text(size: 5.5pt)[#(c + 1)])
    }
    content((15 * w + 0.1, y), anchor: "west", small[周期])
  }
  // 上：只有一个累加器
  content((-0.2, 2.9), anchor: "east", small[一个累加器\ 轮流累加])
  instr(2.7, 0)
  instr(2.2, 6)
  instr(1.7, 12)
  line((0.5 * w, 3.3), (6.5 * w, 3.3), stroke: 0.8pt + warn,
    mark: (start: ">", end: ">", fill: warn, scale: 0.5))
  content((3.5 * w, 3.4), anchor: "south", text(size: 6pt, fill: warn)[相邻两条乘加之间要隔 6 拍])
  content((13 * w, 3.0), anchor: "west", text(size: 6pt, fill: warn)[六级流水里\ 始终只有一级有活干])
  axis(1.45)
  // 下：轮流写多个累加器
  content((-0.2, -0.4), anchor: "east", small[六个以上\ 互不相关的累加器])
  for i in range(6) { instr(0.2 - i * 0.5, i) }
  content((9.6 * w, 0.75), anchor: "south", text(size: 6pt, fill: accent)[每拍发出一条，六级流水全部填满])
  axis(-2.75)
  content((-0.2, -3.45), anchor: "north-west", small[
    一个输出元素要连着累加 18 次，把几个输出通道的累加交错起来发出，
    单元就从每周期 2.67 次乘加回到 16 次。])
})
