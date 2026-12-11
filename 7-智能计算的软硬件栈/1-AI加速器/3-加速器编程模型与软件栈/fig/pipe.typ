// 同步的位置决定流水。上面是第 0 步：搬运与计算轮流进行，端口和阵列总有一个闲着。
// 下面是第 3 步：下一块的搬运先发出去，同步放在本块计算之后，搬运就落进计算的时间里。
// 两条时间线的每一段都由 ../code/p0.c 与 ../code/p3.c 的模型算出，同一个横轴比例。
#import "common.typ": *
#show: base
#let u = 0.000182
#let x0 = 1.65
#canvas(length: 1cm, {
  import draw: *
  let bar(y, a, b, col) = {
    rect((x0 + a * u, y), (x0 + b * u, y + 0.4), fill: col, stroke: 0.3pt + ink)
  }
  let wcol = luma(215)
  let icol = accent.lighten(68%)
  let ocol = accent.lighten(28%)
  let mcol = accent.lighten(85%)
  // 第 0 步
  content((x0 - 1.6, 4.3), anchor: "west", small[第 0 步：同步放在搬运之后])
  content((x0 - 0.1, 3.9), anchor: "east", text(size: 6pt)[搬运引擎])
  content((x0 - 0.1, 3.4), anchor: "east", text(size: 6pt)[运算阵列])
  for (i, s) in (0, 8712, 16172, 23632, 31092, 38552, 46012, 53472).enumerate() {
    if i == 0 or i == 4 {
      bar(3.7, s, s + 1152, wcol)
      bar(3.7, s + 1252, s + 3300, icol)
      bar(3.2, s + 3400, s + 7828, mcol)
      bar(3.7, s + 7828, s + 8612, ocol)
    } else {
      bar(3.7, s, s + 2048, icol)
      bar(3.2, s + 2148, s + 6576, mcol)
      bar(3.7, s + 6576, s + 7360, ocol)
    }
  }
  content((x0 + 62184 * u + 0.1, 3.5), anchor: "west", text(size: 6pt)[62184])
  // 第 3 步
  content((x0 - 1.6, 2.3), anchor: "west", small[第 3 步：同步放在计算之后])
  content((x0 - 0.1, 1.9), anchor: "east", text(size: 6pt)[搬运引擎])
  content((x0 - 0.1, 1.4), anchor: "east", text(size: 6pt)[运算阵列])
  for (a, b) in ((0, 1152), (16552, 17704)) { bar(1.7, a, b, wcol) }
  for (a, b) in ((1152, 3200), (3300, 5348), (8240, 10288), (12396, 14444), (17704, 19752),
    (20708, 22756), (24864, 26912), (29020, 31068)) { bar(1.7, a, b, icol) }
  for (a, b) in ((7456, 8240), (11612, 12396), (15768, 16552), (19924, 20708), (24080, 24864),
    (28236, 29020), (32392, 33176), (36548, 37332)) { bar(1.7, a, b, ocol) }
  for j in range(8) { bar(1.2, 3316 + j * 4156, 3316 + j * 4156 + 4140, mcol) }
  content((x0 + 37332 * u + 0.1, 1.5), anchor: "west", text(size: 6pt)[37332])
  line((x0 + 37332 * u, 1.1), (x0 + 37332 * u, 4.1), stroke: (paint: warn, dash: "dashed",
    thickness: 0.5pt))
  // 横轴
  line((x0, 0.8), (x0 + 64000 * u, 0.8), stroke: 0.8pt + ink, mark: arrow(ink))
  for c in (0, 10000, 20000, 30000, 40000, 50000, 60000) {
    line((x0 + c * u, 0.8), (x0 + c * u, 0.68), stroke: 0.6pt + ink)
    content((x0 + c * u, 0.6), anchor: "north", text(size: 5.5pt)[#c])
  }
  content((x0 + 64000 * u + 0.1, 0.8), anchor: "west", text(size: 6pt)[周期])
  // 图例
  for (i, (col, name)) in ((wcol, [装入权重]), (icol, [装入输入]), (ocol, [写回输出]),
    (mcol, [阵列计算])).enumerate() {
    rect((x0 + i * 2.1, 0.0), (x0 + i * 2.1 + 0.35, 0.22), fill: col, stroke: 0.3pt + ink)
    content((x0 + i * 2.1 + 0.45, 0.11), anchor: "west", text(size: 6pt, name))
  }
})
