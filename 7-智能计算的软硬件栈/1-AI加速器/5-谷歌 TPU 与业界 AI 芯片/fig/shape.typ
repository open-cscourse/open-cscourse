// 第 0 步：运算单元利用率随阵列边长的变化，以及它的两个因子。实心点由 ../code/t0.c 测得。
// 形状因子是装着有用权重的单元占全部单元的比例，流式因子是出结果的拍数占一条指令的比例。
#import "common.typ": *
#show: base
#let X(e) = (calc.log(e, base: 2) - 4) * 1.5
#let Y(v) = (3 + calc.log(v, base: 10)) * 1.5          // 纵轴取对数，从 0.001 到 1
#canvas(length: 1cm, {
  import draw: *
  for v in (0.001, 0.01, 0.1, 1.0) {
    line((0, Y(v)), (X(256.0), Y(v)), stroke: 0.3pt + luma(225))
    content((-0.15, Y(v)), anchor: "east", text(size: 6pt)[#(calc.round(v * 100, digits: 1)) %])
  }
  for e in (16, 32, 64, 128, 256) {
    line((X(e * 1.0), 0), (X(e * 1.0), -0.12), stroke: 0.7pt + ink)
    content((X(e * 1.0), -0.22), anchor: "north", text(size: 6pt)[#e])
  }
  line((0, 0), (X(256.0) + 0.3, 0), stroke: 0.9pt + ink, mark: arrow(ink))
  line((0, 0), (0, Y(1.0) + 0.3), stroke: 0.9pt + ink, mark: arrow(ink))
  content((X(64.0), -0.55), anchor: "north", small[脉动阵列的边长])
  content((-0.95, Y(1.0) + 0.35), anchor: "south-west", small[运算单元利用率])
  let data = (
    (16, 1.0, 0.867, 0.7586), (32, 0.5, 0.760, 0.2609), (64, 0.125, 0.609, 0.0615),
    (128, 0.0312, 0.436, 0.0120), (256, 0.0078, 0.278, 0.0019),
  )
  let series(idx, col, dash) = {
    let pts = ()
    for row in data { pts.push((X(row.at(0) * 1.0), Y(row.at(idx)))) }
    line(..pts, stroke: (paint: col, thickness: 1.1pt, dash: dash))
    for p in pts { circle(p, radius: 0.07, fill: col, stroke: none) }
  }
  series(2, luma(130), "dashed")
  series(1, warn, "dashed")
  series(3, accent, none)
  content((X(84.0), Y(0.82)), anchor: "west", text(size: 6pt, fill: luma(100))[
    流式因子 196∕(196+2n−2)])
  content((X(80.0), Y(0.16)), anchor: "west", text(size: 6pt, fill: warn)[形状因子 32×16∕n²])
  content((X(40.0), Y(0.0022)), anchor: "west", text(size: 6pt, fill: accent)[
    实测利用率，两个因子之积])
  content((0.1, -1.0), anchor: "north-west", small[
    边长翻倍，形状因子减半，流式因子也往下走，两者之积比峰值增长得慢。])
})
