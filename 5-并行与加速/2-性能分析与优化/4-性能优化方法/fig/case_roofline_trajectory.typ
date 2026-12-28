// 5.2.4 成对欧氏距离矩阵四阶优化在双对数屋顶线模型上的跃迁轨迹图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let ox = 1.48
  let oy = 0.90
  let sx = 2.80
  let sy = 1.15

  let px(log_i) = ox + (log_i + 2.0) * sx
  let py(log_p) = oy + (log_p + 1.0) * sy

  // 坐标网格线
  for li in (-2, -1, 0, 1, 2) {
    let x = px(li)
    line((x, oy), (x, py(3.30)), stroke: 0.45pt + grey)
  }
  for lp in (-1, 0, 1, 2, 3) {
    let y = py(lp)
    line((ox, y), (px(2.15), y), stroke: 0.45pt + grey)
  }

  // 坐标轴
  line((ox, oy), (px(2.22), oy), stroke: 0.85pt + ink, mark: arrow(ink))
  line((ox, oy), (ox, py(3.40)), stroke: 0.85pt + ink, mark: arrow(ink))

  // 横轴刻度
  let xticks = ((-2, [$0.01$]), (-1, [$0.1$]), (0, [$1$]), (1, [$10$]), (2, [$100$]))
  for (li, lbl) in xticks {
    let x = px(li)
    line((x, oy), (x, oy - 0.10), stroke: 0.7pt + ink)
    content((x, oy - 0.28), anchor: "center", tiny(lbl))
  }
  content(((ox + px(2.15)) / 2, 0.20), anchor: "center", small[计算强度 $I = W / Q$（FLOP/B，双对数坐标）])

  // 纵轴刻度
  let yticks = ((-1, [$0.1$]), (0, [$1$]), (1, [$10$]), (2, [$100$]), (3, [$1000$]))
  for (lp, lbl) in yticks {
    let y = py(lp)
    line((ox, y), (ox - 0.10, y), stroke: 0.7pt + ink)
    content((ox - 0.18, y), anchor: "east", tiny(lbl))
  }
  content((ox + 0.16, py(3.36)), anchor: "west", tiny[*算力（GFLOP/s）*])

  // 1. 整机主屋顶线 100 GB/s 与 1500 GFLOP/s (平衡点 I = 15, logI = 1.176, logP = 3.176)
  let x_ridge = px(1.176)
  let y_peak = py(3.176)
  line((px(-2.0), py(0.0)), (x_ridge, y_peak), stroke: 1.45pt + warn)
  line((x_ridge, y_peak), (px(2.15), y_peak), stroke: 1.45pt + warn)
  line((x_ridge, oy), (x_ridge, y_peak), stroke: (paint: warn.lighten(30%), thickness: 0.75pt, dash: "dotted"))
  content((x_ridge - 0.10, oy + 0.22), anchor: "east", micro(text(fill: warn)[平衡点 $15$ FLOP/B]))
  content((px(1.66), y_peak + 0.22), anchor: "center", tiny(text(fill: warn)[*十六核峰值 $1500$ GFLOP/s*]))
  content((px(-0.62), py(1.66)), anchor: "center", angle: 22deg, tiny(text(fill: warn)[*整机带宽 $100$ GB/s*]))

  // 2. 单核次级天花板 25 GB/s 带宽斜线、96 GFLOP/s 单核向量峰值、12 GFLOP/s 单累加器依赖链上限
  line((px(-2.0), py(-0.602)), (px(0.584), py(1.982)),
    stroke: (paint: accent, thickness: 0.95pt, dash: "dashed"))
  content((px(-1.54), py(0.06)), anchor: "center", angle: 22deg, micro(text(fill: accent)[单核 $25$ GB/s]))

  line((px(0.584), py(1.982)), (px(2.15), py(1.982)),
    stroke: (paint: accent, thickness: 0.95pt, dash: "dashed"))
  content((px(0.76), py(1.982) + 0.19), anchor: "center", micro(text(fill: accent)[单核八路向量峰值 $96$ GFLOP/s]))

  line((px(-0.319), py(1.079)), (px(2.15), py(1.079)),
    stroke: (paint: gold, thickness: 0.90pt, dash: "dotted"))
  content((px(0.45), py(1.079) + 0.19), anchor: "center", micro(text(fill: gold)[单累加器依赖链上限 $12$ GFLOP/s]))

  // 3. V0 基线说明框
  unit(draw, (px(-1.92), py(-0.92)), (px(-0.76), py(-0.38)),
    align(center)[#micro[*`V0` Python 三重循环*\ $0.015$ GFLOP/s（解释器受限）]],
    bg: grey.lighten(30%), c: ink.lighten(30%), w: 0.7pt)

  // 4. V1 -> V2 -> V3 -> V3' -> V4 跃迁轨迹点
  let p_v1 = (px(-1.125), py(0.255))
  let p_v2 = (px(-0.602), py(0.790))
  let p_v3 = (px(1.338), py(1.029))
  let p_v3b = (px(1.338), py(1.892))
  let p_v4 = (px(1.338), py(3.043))

  line((px(-1.34), py(-0.38)), p_v1, stroke: (paint: ink, thickness: 0.9pt, dash: "dashed"), mark: arrow(ink))
  line(p_v1, p_v2, stroke: 1.15pt + accent, mark: arrow(accent))
  line(p_v2, p_v3, stroke: 1.15pt + gold, mark: arrow(gold))
  line(p_v3, p_v3b, stroke: 1.15pt + purple, mark: arrow(purple))
  line(p_v3b, p_v4, stroke: 1.20pt + okcol, mark: arrow(okcol))

  circle(p_v1, radius: 0.09, fill: accent, stroke: 0.8pt + white)
  circle(p_v2, radius: 0.09, fill: accent, stroke: 0.8pt + white)
  circle(p_v3, radius: 0.09, fill: gold, stroke: 0.8pt + white)
  circle(p_v3b, radius: 0.08, fill: purple, stroke: 0.8pt + white)
  circle(p_v4, radius: 0.10, fill: okcol, stroke: 0.8pt + white)

  // 节点标注（完全避开所有线与箭头）
  content((p_v1.at(0) + 0.15, p_v1.at(1) - 0.22), anchor: "west",
    micro[*`V1` 数组批处理* ($0.075$, $1.80$)])
  content((p_v2.at(0) - 0.14, p_v2.at(1) + 0.18), anchor: "east",
    micro[*`V2` 代数展开* ($0.25$, $6.17$)])
  content((px(0.38), py(0.62)), anchor: "center",
    micro(text(fill: gold)[*分块减存 $87$ 倍向右越过平衡点*]))
  content((p_v3.at(0) + 0.14, p_v3.at(1) - 0.26), anchor: "west",
    micro[*`V3` 缓存分块*\ ($21.8$, $10.69$)])
  content((p_v3b.at(0) + 0.14, p_v3b.at(1) - 0.22), anchor: "west",
    micro(text(fill: purple)[单核八累加器\ ($78.0$ GFLOP/s)]))
  content((p_v4.at(0) + 0.14, p_v4.at(1) - 0.14), anchor: "west",
    micro(text(fill: okcol)[*`V4` 十六核并行*\ $1105$ GFLOP/s]))
})
