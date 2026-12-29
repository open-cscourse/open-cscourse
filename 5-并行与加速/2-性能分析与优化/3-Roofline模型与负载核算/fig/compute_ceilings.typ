#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  let ox = 1.60
  let oy = 1.00
  let pw = 8.95
  let ph = 5.65
  let lx(li) = ox + ((li + 1.5) / 4.3) * pw
  let ly(lp) = oy + ((lp + 0.2) / 3.7) * ph

  for (li, lbl) in ((-1.0, [$0.1$]), (0.0, [$1$]), (1.0, [$10$]), (2.0, [$10^2$])) {
    line((lx(li), oy), (lx(li), oy + ph), stroke: (paint: grey.darken(10%), thickness: 0.5pt))
    content((lx(li), oy - 0.30), anchor: "center", tiny[#lbl])
  }
  for (lp, lbl) in ((0.0, [$1$]), (1.0, [$10$]), (2.0, [$10^2$]), (3.0, [$10^3$])) {
    line((ox, ly(lp)), (ox + pw, ly(lp)), stroke: (paint: grey.darken(10%), thickness: 0.5pt))
    content((ox - 0.14, ly(lp)), anchor: "east", tiny[#lbl])
  }

  line((ox, oy), (ox + pw + 0.25, oy), stroke: 0.9pt + ink, mark: arrow(ink))
  line((ox, oy), (ox, oy + ph + 0.25), stroke: 0.9pt + ink, mark: arrow(ink))
  content((ox + pw / 2, 0.20), anchor: "center", small[算术强度 $I$（FLOP/B，16 核 3.0 GHz 双精度 CPU）])
  content((ox - 0.10, oy + ph + 0.48), anchor: "west", small[吞吐率 $P$（GFLOP/s）])

  // Bandwidth slopes
  line((lx(-1.5), ly(0.5)), (lx(1.186), ly(3.186)), stroke: 1.4pt + ink)
  content((lx(-1.42), ly(2.25)), anchor: "west", tiny[主存峰值 100 GB/s])
  line((lx(-1.297), ly(-0.2)), (lx(2.089), ly(3.186)), stroke: (paint: bad, thickness: 0.9pt, dash: "dashed"))
  content((lx(-0.45), ly(0.42)), anchor: "west", tiny(text(fill: bad)[跨步 12.5 GB/s]))

  // 4 horizontal compute ceilings, labels neatly right-aligned at lx(2.42), arrows at lx(2.62)
  line((lx(1.186), ly(3.186)), (lx(2.8), ly(3.186)), stroke: 1.5pt + okcol)
  content((lx(2.48), ly(3.40)), anchor: "east", tiny(text(fill: okcol)[16 核整机顶 1536 GFLOP/s]))

  line((lx(-0.018), ly(1.982)), (lx(2.8), ly(1.982)), stroke: (paint: accent, thickness: 1.1pt, dash: "dashed"))
  content((lx(2.48), ly(2.22)), anchor: "east", tiny(text(fill: accent)[单核 SIMD 96 GFLOP/s]))

  line((lx(-0.921), ly(1.079)), (lx(2.8), ly(1.079)), stroke: (paint: gold, thickness: 1.1pt, dash: "dashed"))
  content((lx(2.48), ly(1.32)), anchor: "east", tiny(text(fill: gold)[多累加器 FMA 12 GFLOP/s]))

  line((lx(-1.5), ly(0.176)), (lx(2.8), ly(0.176)), stroke: (paint: bad, thickness: 1.1pt, dash: "dashed"))
  content((lx(2.48), ly(0.42)), anchor: "east", tiny(text(fill: bad)[单累加器标量 1.5 GFLOP/s]))

  let ax = lx(2.64)
  for (ya, yb) in ((0.23, 1.02), (1.14, 1.92), (2.04, 3.12)) {
    line((ax, ly(ya)), (ax, ly(yb)), stroke: 1.0pt + purple, mark: arrow(purple))
  }

  let cx1 = 11.15
  let cx2 = 16.75
  box_card(draw, (cx1, 3.95), (cx2, 6.65),
    [#text(fill: purple)[四级算力天花板压制] \ #v(3pt)
     #tiny[单累加器受流水延迟压在 1.5G \ 展开 8 累加器与 FMA 升至 12G \ 开 8 路 SIMD 与 16 核共提速千倍]],
    bg: purple.lighten(93%), c: purple, w: 0.85pt)

  box_card(draw, (cx1, 1.00), (cx2, 3.60),
    [#text(fill: accent)[归因与调优次序] \ #v(3pt)
     #tiny[位于算力区却远低于整机平顶时 \ 须逐级开启指令并行、向量指令 \ 与多核线程消除内部子天花板]],
    bg: accent.lighten(93%), c: accent, w: 0.85pt)
})
