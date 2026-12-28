// 5.2.5 单累加器串行关键路径 vs 多累加器并行依赖链及寄存器溢出拐点曲线图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左半图 x in [0, 6.72]: 4x1 串行关键路径 vs 4x4 并行依赖链
  rect((0, 0.12), (3.12, 6.20), radius: 0.10, fill: warn.lighten(95%), stroke: 0.8pt + warn)
  content((1.56, 5.90), anchor: "center", tiny(text(fill: warn)[*`4x1` 单累加串行链*]))
  content((1.56, 5.54), anchor: "center", tiny[关键路径长 $4 times 4 = 16$ 拍])

  unit(draw, (0.90, 4.86), (2.22, 5.30), tiny[`acc` 初值], bg: white, c: warn)
  for i in range(4) {
    let y0 = 3.84 - i * 0.95
    unit(draw, (0.56, y0), (2.56, y0 + 0.56), tiny[`FMA` $+ alpha dot a[i+#str(i)]$], bg: warn.lighten(84%), c: warn)
    let y_prev = if i == 0 { 4.86 } else { 3.84 - (i - 1) * 0.95 }
    line((1.56, y_prev), (1.56, y0 + 0.56), stroke: 0.85pt + warn, mark: arrow(warn))
  }
  content((1.56, 0.44), anchor: "center", tiny(text(fill: warn)[*`CPE = 4.00`（延迟锁住）*]))

  // 4x4 并行累加链
  rect((3.30, 0.12), (6.72, 6.20), radius: 0.10, fill: okcol.lighten(95%), stroke: 0.8pt + okcol)
  content((5.01, 5.90), anchor: "center", tiny(text(fill: okcol)[*`4x4` 重新结合并行链*]))
  content((5.01, 5.54), anchor: "center", tiny[四链并发，单步仅 $4$ 拍])

  for j in range(2) {
    for r in range(2) {
      let idx = j * 2 + r
      let x0 = 3.50 + j * 1.62
      let y_top = if r == 0 { 4.72 } else { 2.42 }
      unit(draw, (x0, y_top), (x0 + 1.40, y_top + 0.50), tiny[`acc`#str(idx)], bg: white, c: okcol)
      unit(draw, (x0, y_top - 0.96), (x0 + 1.40, y_top - 0.36), tiny[`FMA` 链 #str(idx)], bg: okcol.lighten(82%), c: okcol)
      line((x0 + 0.70, y_top), (x0 + 0.70, y_top - 0.36), stroke: 0.85pt + okcol, mark: arrow(okcol))
    }
  }
  content((5.01, 0.86), anchor: "center", tiny[尾声执行树状归约合并])
  content((5.01, 0.44), anchor: "center", tiny(text(fill: okcol)[*`CPE = 1.00`（缩至 $1\/k$）*]))

  // 右半图 x in [7.78, 13.94]: 吞吐率随累加器路数 k 的饱和与溢出曲线
  let ox = 7.80
  let oy = 0.88
  let pw = 5.92
  let ph = 4.65
  let kx(i) = ox + 0.30 + i * ((pw - 0.60) / 6.0)
  let py(g) = oy + (g / 108.0) * ph

  // 寄存器溢出阴影区 k > 12
  rect((kx(4) + 0.18, oy), (ox + pw, oy + ph), fill: warn.lighten(92%), stroke: none)
  content(((kx(4) + 0.18 + ox + pw) / 2, py(40.0)), anchor: "center",
    align(center, tiny(text(fill: warn)[*寄存器溢出*\ *栈访存退化区*])))

  for (g, lbl) in ((0.0, [$0$]), (24.0, [$24$]), (48.0, [$48$]), (72.0, [$72$]), (96.0, [$96$])) {
    line((ox, py(g)), (ox + pw, py(g)), stroke: (paint: grey.darken(12%), thickness: 0.5pt))
    content((ox - 0.10, py(g)), anchor: "east", tiny[#lbl])
  }
  line((ox, py(96.0)), (ox + pw, py(96.0)), stroke: (paint: okcol, thickness: 0.9pt, dash: "dashed"))

  let ks = ([1], [2], [4], [8], [12], [16], [24])
  for (i, kl) in ks.enumerate() {
    line((kx(i), oy), (kx(i), oy - 0.08), stroke: 0.7pt + ink)
    content((kx(i), oy - 0.26), anchor: "center", tiny[#kl])
  }

  line((ox, oy), (ox + pw + 0.18, oy), stroke: 0.85pt + ink, mark: arrow(ink))
  line((ox, oy), (ox, oy + ph + 0.20), stroke: 0.85pt + ink, mark: arrow(ink))
  content((ox + pw / 2, 0.18), anchor: "center", small[并行累加器路数 $k$（可用累加寄存器上限 $12$）])
  content((ox - 0.18, oy + ph + 0.44), anchor: "west", small[单核实测算力（GFLOP/s，$L=4, R=2$）])

  let v_pts = (12.0, 24.0, 48.0, 96.0, 96.0, 76.8, 64.0)
  for i in range(6) {
    let col = if i >= 4 { warn } else { okcol }
    line((kx(i), py(v_pts.at(i))), (kx(i + 1), py(v_pts.at(i + 1))), stroke: 1.3pt + col)
  }
  for i in range(7) {
    let col = if i >= 5 { warn } else { okcol }
    circle((kx(i), py(v_pts.at(i))), radius: 0.08, fill: col, stroke: none)
  }
  content(((kx(3) + kx(4)) / 2, py(96.0) + 0.30), anchor: "center", tiny(text(fill: okcol)[*$k_"min"=8$ 达峰值*]))
  content((kx(1) - 0.05, py(35.0)), anchor: "center", tiny(text(fill: okcol)[*八路向量*]))

  let s_pts = (1.5, 3.0, 6.0, 12.0, 12.0, 9.6, 8.0)
  for i in range(6) {
    line((kx(i), py(s_pts.at(i))), (kx(i + 1), py(s_pts.at(i + 1))), stroke: 1.1pt + accent)
  }
  for i in range(7) {
    circle((kx(i), py(s_pts.at(i))), radius: 0.065, fill: accent, stroke: none)
  }
  content((kx(3), py(12.0) + 0.30), anchor: "center", tiny(text(fill: accent)[*标量 `12.0 G/s`*]))
})
