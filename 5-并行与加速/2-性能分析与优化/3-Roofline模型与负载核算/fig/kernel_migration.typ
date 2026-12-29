#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  let ox = 1.60
  let oy = 1.00
  let pw = 8.95
  let ph = 5.65
  let lx(li) = ox + ((li + 2.0) / 5.5) * pw
  let ly(lp) = oy + (lp / 6.3) * ph

  for (li, lbl) in ((-2.0, [$10^(-2)$]), (-1.0, [$10^(-1)$]), (0.0, [$1$]), (1.0, [$10$]), (2.0, [$10^2$]), (3.0, [$10^3$])) {
    line((lx(li), oy), (lx(li), oy + ph), stroke: (paint: grey.darken(10%), thickness: 0.5pt))
    content((lx(li), oy - 0.30), anchor: "center", tiny[#lbl])
  }
  for (lp, lbl) in ((0.0, [$1$]), (1.0, [$10$]), (2.0, [$10^2$]), (3.0, [$10^3$]), (4.0, [$10^4$]), (5.0, [$10^5$]), (6.0, [$10^6$])) {
    line((ox, ly(lp)), (ox + pw, ly(lp)), stroke: (paint: grey.darken(10%), thickness: 0.5pt))
    content((ox - 0.14, ly(lp)), anchor: "east", tiny[#lbl])
  }

  line((ox, oy), (ox + pw + 0.25, oy), stroke: 0.9pt + ink, mark: arrow(ink))
  line((ox, oy), (ox, oy + ph + 0.25), stroke: 0.9pt + ink, mark: arrow(ink))
  content((ox + pw / 2, 0.20), anchor: "center", small[算术强度 $I$（FLOP/B，对数坐标）])
  content((ox - 0.10, oy + ph + 0.48), anchor: "west", small[可达吞吐率 $P$（GFLOP/s）])

  // H100 BF16
  line((lx(-2.0), ly(1.525)), (lx(2.470), ly(5.995)), (lx(3.5), ly(5.995)), stroke: 1.4pt + gold)
  line((lx(2.470), oy), (lx(2.470), ly(5.995)), stroke: (paint: gold, thickness: 0.7pt, dash: "dashed"))
  content((lx(2.38), ly(6.22)), anchor: "east", tiny(text(fill: gold)[H100 半精度 989 TFLOP/s（$I^* approx 295$）]))

  // 16-core FP64 CPU
  line((lx(-2.0), ly(0.0)), (lx(1.186), ly(3.186)), (lx(3.5), ly(3.186)), stroke: 1.4pt + accent)
  line((lx(1.186), oy), (lx(1.186), ly(3.186)), stroke: (paint: accent, thickness: 0.7pt, dash: "dashed"))
  content((lx(2.52), ly(3.48)), anchor: "west", tiny(text(fill: accent)[16 核 CPU 1.54T]))

  // Kernel points
  circle((lx(-1.380), ly(0.620)), radius: 0.10, fill: bad, stroke: 0.6pt + white)
  content((lx(-1.26), ly(0.46)), anchor: "west", tiny(text(fill: bad)[向量加]))

  circle((lx(-0.778), ly(1.222)), radius: 0.10, fill: bad, stroke: 0.6pt + white)
  content((lx(-0.66), ly(1.06)), anchor: "west", tiny(text(fill: bad)[稀疏 SpMV]))

  circle((lx(0.0), ly(3.525)), radius: 0.10, fill: gold, stroke: 0.6pt + white)
  content((lx(-0.12), ly(3.84)), anchor: "east", tiny(text(fill: gold)[GEMV]))

  circle((lx(1.793), ly(5.318)), radius: 0.10, fill: purple, stroke: 0.6pt + white)
  content((lx(1.68), ly(5.48)), anchor: "east", tiny(text(fill: purple)[瘦矩阵乘 $B=64$]))

  circle((lx(2.232), ly(3.186)), radius: 0.10, fill: okcol, stroke: 0.6pt + white)
  content((lx(1.92), ly(2.78)), anchor: "center", tiny(text(fill: okcol)[CPU GEMM]))

  circle((lx(3.135), ly(5.995)), radius: 0.10, fill: okcol, stroke: 0.6pt + white)
  content((lx(3.05), ly(5.60)), anchor: "center", tiny(text(fill: okcol)[H100 GEMM]))

  let cx1 = 11.15
  let cx2 = 16.75
  box_card(draw, (cx1, 4.00), (cx2, 6.65),
    [#text(fill: bad)[低复用算子困于左斜坡] \ #v(3pt)
     #tiny[向量加（$1\/24$）与稀疏 SpMV \ 稠密 GEMV（$approx 1.0$）无权重复用 \ 吞吐仅及峰值算力千分之三]],
    bg: bad.lighten(93%), c: bad, w: 0.85pt)

  box_card(draw, (cx1, 1.00), (cx2, 3.65),
    [#text(fill: okcol)[数据复用驱动落点右移] \ #v(3pt)
     #tiny[凑批将 GEMV 推向瘦矩阵乘 \ 大维稠密 GEMM 强度随 $n$ 增长 \ 跨越平衡拐点抵达算力平顶]],
    bg: okcol.lighten(93%), c: okcol, w: 0.85pt)
})
