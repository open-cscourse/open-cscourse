// 左：乘法加加法两条指令与乘加融合一条指令的对照。右：八个分道的部分和走三步归约成一个数。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // ===== 左半：两条指令与一条指令 =====
  content((0, 3.5), anchor: "west", small[两条指令，两次舍入])
  unit(draw, (0, 2.6), (2.5, 3.14), mono("vmulps"))
  line((1.25, 2.6), (1.25, 2.2), stroke: 0.8pt + ink, mark: arrow(ink))
  content((1.35, 2.4), anchor: "west", small[中间结果舍入])
  unit(draw, (0, 1.66), (2.5, 2.2), mono("vaddps"))
  line((1.25, 1.66), (1.25, 1.3), stroke: 0.8pt + ink, mark: arrow(ink))
  content((1.35, 1.48), anchor: "west", small[结果再舍入])
  content((0, 0.75), anchor: "west", text(size: 6.5pt, fill: accent)[一条指令，一次舍入])
  unit(draw, (0, -0.15), (2.5, 0.39), mono("vfmadd231ps"), new: true)
  line((1.25, -0.15), (1.25, -0.5), stroke: 0.8pt + accent, mark: arrow(accent))
  content((1.35, -0.33), anchor: "west", text(size: 6.5pt, fill: accent)[只在最后舍入一次])
  // ===== 右半：归约树 =====
  let x0 = 5.0
  let c = 0.68
  content((x0, 3.5), anchor: "west", small[八个分道的部分和归约成一个数])
  let leaf(i, y, n, label) = {
    let w = 8 * c / n
    rect((x0 + i * w, y), (x0 + i * w + w - 0.08, y + 0.44), radius: 0.05,
      stroke: 0.8pt + accent, fill: accent.lighten(88%))
    content((x0 + i * w + (w - 0.08) / 2, y + 0.22), text(size: 5.5pt, label))
  }
  for i in range(8) { leaf(i, 2.6, 8, [acc#i]) }
  for (i, t) in (([0,4], [1,5], [2,6], [3,7])).enumerate() { leaf(i, 1.5, 4, t) }
  for (i, t) in (([0,2,4,6], [1,3,5,7])).enumerate() { leaf(i, 0.4, 2, t) }
  leaf(0, -0.7, 1, [点积])
  // 连线：高半边的分道搬到低位，再做一次分道加法
  let down(y1, y0, n) = {
    let w = 8 * c / n
    let wn = 16 * c / n
    let h = calc.div-euclid(n, 2)
    for i in range(h) {
      line((x0 + i * w + (w - 0.08) / 2, y1), (x0 + i * wn + (wn - 0.08) / 2, y0 + 0.44),
        stroke: 0.7pt + accent, mark: arrow(accent))
      line((x0 + (i + h) * w + (w - 0.08) / 2, y1),
        (x0 + i * wn + (wn - 0.08) / 2, y0 + 0.44), stroke: 0.7pt + accent, mark: arrow(accent))
    }
  }
  down(2.6, 1.5, 8)
  down(1.5, 0.4, 4)
  down(0.4, -0.7, 2)
  for (i, t) in ((2.05, [第一步]), (0.95, [第二步]), (-0.15, [第三步])).enumerate() {
    content((x0 + 8 * c + 0.2, t.at(0)), anchor: "west", small(t.at(1)))
  }
  content((x0 + 8 * c + 0.2, -1.0), anchor: "west", small[每一步一条置换指令加一条加法指令])
})
