// 第 4 步：双缓冲之后的时间线，每一段的起止周期由 ../code/d4.c 的模型算出。
// 搬运引擎与阵列各占一行，阵列从第 3300 拍起一直不停，直到最后一块输出要搬回片外。
#import "common.typ": *
#show: base
#let u = 0.00024
#let x0 = 1.9
#canvas(length: 1cm, {
  import draw: *
  let bar(y, a, b, col, label) = {
    rect((x0 + a * u, y), (x0 + b * u, y + 0.46), fill: col, stroke: 0.4pt + ink)
    if label != none { content((x0 + (a + b) / 2 * u, y + 0.23), text(size: 5pt, label)) }
  }
  content((x0 - 0.15, 2.43), anchor: "east", small[搬运引擎])
  content((x0 - 0.15, 1.33), anchor: "east", small[运算阵列])
  // 搬运引擎：装入权重、装入输入、写回输出
  let wgt_ = ((0, 1152), (5248, 6400))
  let inp = ((1152, 3200), (3200, 5248), (8224, 10272), (12364, 14412), (16504, 18552),
    (20644, 22692), (24784, 26832), (28924, 30972))
  let out = ((7440, 8224), (11580, 12364), (15720, 16504), (19860, 20644), (24000, 24784),
    (28140, 28924), (32280, 33064), (36420, 37204))
  for (a, b) in wgt_ { bar(2.2, a, b, luma(220), none) }
  for (a, b) in inp { bar(2.2, a, b, accent.lighten(70%), none) }
  for (a, b) in out { bar(2.2, a, b, accent.lighten(30%), none) }
  // 运算阵列：八块连着算完
  for j in range(8) {
    bar(1.1, 3300 + j * 4140, 3300 + (j + 1) * 4140, accent.lighten(85%), [算第 #j 块])
  }
  // 时间轴
  line((x0, 0.9), (x0 + 40000 * u, 0.9), stroke: 0.8pt + ink, mark: arrow(ink))
  for c in (0, 10000, 20000, 30000) {
    line((x0 + c * u, 0.9), (x0 + c * u, 0.78), stroke: 0.7pt + ink)
    content((x0 + c * u, 0.7), anchor: "north", text(size: 6pt)[#c])
  }
  content((x0 + 40000 * u + 0.1, 0.9), anchor: "west", small[周期])
  // 三段的说明
  line((x0, 3.05), (x0 + 3300 * u, 3.05), stroke: 0.8pt + warn,
    mark: (start: ">", end: ">", fill: warn, scale: 0.5))
  content((x0 + 1700 * u, 3.15), anchor: "south", text(size: 6pt, fill: warn)[
    装入第一块的 3300 拍])
  line((x0 + 3300 * u, 3.05), (x0 + 36420 * u, 3.05), stroke: 0.8pt + accent,
    mark: (start: ">", end: ">", fill: accent, scale: 0.5))
  content((x0 + 20000 * u, 3.15), anchor: "south", text(size: 6pt, fill: accent)[
    阵列连续工作的 33120 拍，期间的搬运全部藏在下面])
  line((x0 + 36420 * u, 3.05), (x0 + 37204 * u, 3.05), stroke: 0.8pt + warn)
  content((x0 + 37204 * u + 0.1, 3.05), anchor: "west", text(size: 6pt, fill: warn)[
    写回最后一块的 784 拍])
  // 图例
  for (i, (col, name)) in ((luma(220), [装入权重]), (accent.lighten(70%), [装入输入],),
    (accent.lighten(30%), [写回输出])).enumerate() {
    rect((x0 + i * 2.2, 0.1), (x0 + i * 2.2 + 0.4, 0.34), fill: col, stroke: 0.4pt + ink)
    content((x0 + i * 2.2 + 0.5, 0.22), anchor: "west", text(size: 6pt, name))
  }
  content((x0 - 1.4, -0.5), anchor: "north-west", small[
    搬运引擎一共忙 24960 拍，全部落在阵列工作的区间里；总时间 37204 拍，比第 3 步的 62184 拍少了四成。])
})
