// 第 0 步：阵列边长从 16 改成 256 之后，这个层只用得上左上角的 32 行与 16 列，
// 一条矩阵指令的 770 拍里也只有 196 拍在出结果。数据由 ../code/t0.c 测得。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左边：256×256 的阵列，画成 16×16 个格子，一格代表 16×16 个乘加单元
  let s = 0.22
  for r in range(16) {
    for c in range(16) {
      rect((c * s, -r * s), (c * s + s, -r * s - s), stroke: 0.25pt + luma(180), fill: grey)
    }
  }
  rect((0, 0), (1 * s, -2 * s), stroke: 1.1pt + accent, fill: accent.lighten(70%))
  content((16 * s / 2, 0.15), anchor: "south", small[256×256 个乘加单元])
  line((-0.15, 0), (-0.15, -2 * s), stroke: 0.8pt + accent,
    mark: (start: ">", end: ">", fill: accent, scale: 0.5))
  content((-0.28, -1 * s), anchor: "east", text(size: 6pt, fill: accent)[32 行])
  line((0, -16 * s - 0.15), (1 * s, -16 * s - 0.15), stroke: 0.8pt + accent,
    mark: (start: ">", end: ">", fill: accent, scale: 0.5))
  content((8 * s, -16 * s - 0.3), anchor: "north", text(size: 6pt, fill: accent)[
    16 列。蓝色这一小块与上一小节那台 16×16 机器的规模相当，\
    装着有用权重的只有 512 个单元，占 0.78%])

  // 右边：一条矩阵指令的 770 拍
  let x0 = 4.6
  let u = 5.7 / 770
  let seg(a, b, col, label) = {
    rect((x0 + a * u, -1.6), (x0 + b * u, -1.1), fill: col, stroke: 0.4pt + ink)
    if label != none { content((x0 + (a + b) / 2 * u, -1.35), text(size: 6pt, label)) }
  }
  seg(0, 60, warn.lighten(60%), none)
  seg(60, 315, luma(215), [填充 255])
  seg(315, 511, accent.lighten(40%), [出结果 196])
  seg(511, 766, luma(215), [排空 255])
  seg(766, 770, luma(245), none)
  line((x0 + 30 * u, -1.75), (x0 + 30 * u, -2.0), stroke: 0.5pt + warn)
  content((x0 + 30 * u, -2.0), anchor: "north", text(size: 6pt, fill: warn)[权重移入露出的 60 拍])
  line((x0, -0.9), (x0 + 770 * u, -0.9), stroke: 0.8pt + ink,
    mark: (start: ">", end: ">", fill: ink, scale: 0.5))
  content((x0 + 385 * u, -0.78), anchor: "south", small[一条矩阵指令 770 拍])
  content((x0 - 0.4, -2.6), anchor: "north-west", small[
    整个层由 72 条这样的指令算完，阵列忙的 55380 拍里有 36720 拍在填充与排空、\
    4260 拍在等权重移入；边长 16 时这两项只有 4320 拍和 0 拍。])
})
