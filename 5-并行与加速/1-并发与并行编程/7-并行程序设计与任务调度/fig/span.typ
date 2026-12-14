// 第 4 步：工作量与深度。左边是计算图：k 条互不相关的依赖链，末端汇总成一个数。
// 右边是实测加速比与两条界，数字由 ../code/t4.c 测得（两条线程）。
#import "common.typ": *
#show: base
#let ks = (1, 2, 3, 4, 8, 16)
#let sp = (1.00, 2.00, 1.49, 1.99, 1.98, 1.98)
#let lo = (0.67, 1.00, 1.20, 1.33, 1.60, 1.78)
#let up = (1.00, 2.00, 2.00, 2.00, 2.00, 2.00)
#canvas(length: 1cm, {
  import draw: *
  // 左：计算图
  for c in range(3) {
    let x = 0.5 + c * 0.75
    for j in range(5) {
      circle((x, 3.5 - j * 0.6), radius: 0.14, stroke: 0.7pt + ink, fill: grey)
      if j > 0 { line((x, 3.5 - j * 0.6 + 0.14), (x, 3.5 - j * 0.6 + 0.46), stroke: 0.6pt + ink) }
    }
    line((x, 0.95), (1.25, 0.55), stroke: 0.6pt + accent)
  }
  circle((1.25, 0.4), radius: 0.16, stroke: 1pt + accent, fill: accent.lighten(80%))
  content((2.1, 3.9), anchor: "north", tiny[k 条链])
  line((0.2, 3.64), (0.2, 0.9), stroke: 0.8pt + warn, mark: (start: ">", end: ">",
    fill: warn, scale: 0.5))
  content((0.1, 2.3), anchor: "east", tiny(text(fill: warn)[深度 D]))
  content((2.6, 2.3), anchor: "west", box(width: 2.2cm, tiny[
    工作量 W 是全部节点数，深度 D 是最长的一条链。这里 W 固定，所以 $W slash D = k$。]))
  // 右：加速比与界
  let bx = 6.4
  let x(i) = bx + 0.75 * i
  let y(v) = 0.55 + v * 1.45
  // 界之间的带
  for i in range(5) {
    line((x(i), y(lo.at(i))), (x(i + 1), y(lo.at(i + 1))), (x(i + 1), y(up.at(i + 1))),
      (x(i), y(up.at(i))), close: true, stroke: none, fill: accent.lighten(90%))
  }
  line((bx - 0.1, y(0)), (x(5) + 0.4, y(0)), stroke: 0.8pt + ink, mark: arrow(ink))
  line((bx - 0.1, y(0)), (bx - 0.1, y(2.3)), stroke: 0.8pt + ink, mark: arrow(ink))
  for v in (0, 1, 2) {
    line((bx - 0.18, y(v)), (bx - 0.1, y(v)), stroke: 0.7pt + ink)
    content((bx - 0.24, y(v)), anchor: "east", tiny[#v])
  }
  content((bx - 0.3, y(2.3)), anchor: "south-east", small[加速比])
  for i in range(6) { content((x(i), y(0) - 0.12), anchor: "north", tiny[#ks.at(i)]) }
  content((x(2.5), y(0) - 0.42), anchor: "north", small[链的条数 k，也就是 W/D])
  for i in range(5) {
    line((x(i), y(up.at(i))), (x(i + 1), y(up.at(i + 1))), stroke: 0.9pt + ink)
    line((x(i), y(lo.at(i))), (x(i + 1), y(lo.at(i + 1))),
      stroke: (dash: "dashed", paint: ink, thickness: 0.8pt))
    line((x(i), y(sp.at(i))), (x(i + 1), y(sp.at(i + 1))), stroke: 1.3pt + accent)
  }
  for i in range(6) { circle((x(i), y(sp.at(i))), radius: 0.055, fill: accent, stroke: none) }
  content((x(4), y(2.0) + 0.1), anchor: "south", tiny[上界 min(P, W/D)])
  content((x(5), y(1.78) - 0.12), anchor: "north-east", tiny[布伦特界 W/(W/P + D)])
  content((x(2), y(1.49) - 0.1), anchor: "north", tiny(text(fill: accent)[1.49]))
  content((x(0), y(1.0) + 0.1), anchor: "south-west", tiny(text(fill: accent)[1.00]))
  content((0, -0.1), anchor: "north-west", box(width: 13cm, small[
    只有一条链时两条线程一点也快不了：上限不由处理器数决定，而由最长依赖链决定。
    k = 3 的那一档掉到 1.49，是因为两条线程分三条链必有一条要做两条，
    实测的六档全部落在两条界之间。]))
})
