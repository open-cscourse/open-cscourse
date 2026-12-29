#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *
  let ox = 1.8
  let oy = 1.05
  let sx = 3.25
  let sy = 1.30

  let px(log_i) = ox + (log_i + 2.0) * sx
  let py(log_p) = oy + (log_p + 1.0) * sy

  for li in (-2, -1, 0, 1, 2) {
    line((px(li), oy), (px(li), py(3.30)), stroke: 0.45pt + grey)
  }
  for lp in (-1, 0, 1, 2, 3) {
    line((ox, py(lp)), (px(2.15), py(lp)), stroke: 0.45pt + grey)
  }

  line((ox, oy), (px(2.22), oy), stroke: 0.85pt + ink, mark: arrow(ink))
  line((ox, oy), (ox, py(3.42)), stroke: 0.85pt + ink, mark: arrow(ink))

  for (li, lbl) in ((-2, [$0.01$]), (-1, [$0.1$]), (0, [$1$]), (1, [$10$]), (2, [$100$])) {
    line((px(li), oy), (px(li), oy - 0.12), stroke: 0.7pt + ink)
    content((px(li), oy - 0.34), anchor: "center", tiny(lbl))
  }
  content(((ox + px(2.15)) / 2, 0.22), anchor: "center", small[计算强度 $I = W / Q$（FLOP/B）])

  for (lp, lbl) in ((-1, [$0.1$]), (0, [$1$]), (1, [$10$]), (2, [$100$]), (3, [$1000$])) {
    line((ox, py(lp)), (ox - 0.12, py(lp)), stroke: 0.7pt + ink)
    content((ox - 0.22, py(lp)), anchor: "east", tiny(lbl))
  }
  content((ox + 0.18, py(3.38)), anchor: "west", tiny[算力（GFLOP/s）])

  let x_ridge = px(1.176)
  let y_peak = py(3.176)
  line((px(-2.0), py(0.0)), (x_ridge, y_peak), stroke: 1.4pt + bad)
  line((x_ridge, y_peak), (px(2.15), y_peak), stroke: 1.4pt + bad)
  line((x_ridge, oy), (x_ridge, y_peak), stroke: (paint: bad.lighten(30%), thickness: 0.75pt, dash: "dotted"))
  content((x_ridge - 0.12, oy + 0.26), anchor: "east", micro(text(fill: bad)[平衡点 15]))
  content((px(1.66), y_peak + 0.24), anchor: "center", tiny(text(fill: bad)[十六核峰值 1500]))
  content((px(-0.65), py(1.66)), anchor: "center", angle: 21deg, tiny(text(fill: bad)[整机带宽 100 GB/s]))

  line((px(-2.0), py(-0.602)), (px(0.584), py(1.982)), stroke: (paint: accent, thickness: 0.9pt, dash: "dashed"))
  content((px(-1.50), py(0.08)), anchor: "center", angle: 21deg, micro(text(fill: accent)[单核 25 GB/s]))
  line((px(0.584), py(1.982)), (px(2.15), py(1.982)), stroke: (paint: accent, thickness: 0.9pt, dash: "dashed"))
  content((px(0.75), py(1.982) + 0.22), anchor: "center", micro(text(fill: accent)[单核向量峰值 96]))
  line((px(-0.319), py(1.079)), (px(2.15), py(1.079)), stroke: (paint: gold, thickness: 0.85pt, dash: "dotted"))
  content((px(0.38), py(1.079) + 0.22), anchor: "center", micro(text(fill: gold)[单累加器上限 12]))

  unit(draw, (px(-1.92), py(-0.92)), (px(-0.68), py(-0.32)),
    micro[V0 纯循环 0.015\ 解释器受限],
    bg: grey.lighten(35%), c: ink.lighten(30%), w: 0.7pt)

  let p_v1 = (px(-1.125), py(0.255))
  let p_v2 = (px(-0.602), py(0.790))
  let p_v3 = (px(1.338), py(1.029))
  let p_v3b = (px(1.338), py(1.892))
  let p_v4 = (px(1.338), py(3.043))

  line((px(-1.30), py(-0.32)), p_v1, stroke: (paint: ink, thickness: 0.85pt, dash: "dashed"), mark: arrow(ink))
  line(p_v1, p_v2, stroke: 1.15pt + accent, mark: arrow(accent))
  line(p_v2, p_v3, stroke: 1.15pt + gold, mark: arrow(gold))
  line(p_v3, p_v3b, stroke: 1.15pt + purple, mark: arrow(purple))
  line(p_v3b, p_v4, stroke: 1.2pt + okcol, mark: arrow(okcol))

  for (pt, col) in ((p_v1, accent), (p_v2, accent), (p_v3, gold), (p_v3b, purple), (p_v4, okcol)) {
    circle(pt, radius: 0.11, fill: col, stroke: 0.8pt + white)
  }

  content((p_v1.at(0) + 0.18, p_v1.at(1) - 0.22), anchor: "west", micro[V1 批处理 (0.075, 1.80)])
  content((p_v2.at(0) - 0.18, p_v2.at(1) + 0.28), anchor: "east", micro[V2 代数化 (0.25, 6.17)])
  content((px(0.38), py(0.58)), anchor: "center", micro(text(fill: gold)[分块减存 87 倍越过平衡点]))
  content((p_v3.at(0) + 0.16, p_v3.at(1) - 0.24), anchor: "west", micro[V3 缓存分块 (21.8, 10.69)])
  content((p_v3b.at(0) + 0.16, p_v3b.at(1) - 0.20), anchor: "west", micro(text(fill: purple)[八累加器 78.0]))
  content((p_v4.at(0) + 0.16, p_v4.at(1) - 0.16), anchor: "west", micro(text(fill: okcol)[V4 十六核 1105]))
})
