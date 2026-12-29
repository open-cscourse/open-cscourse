// 分组卷积无参数通道混洗与 ShuffleNetV2 等宽二分低访存模块。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：无参数通道混洗
  rect((0, 0), (7.65, 6.45), radius: 0.16, fill: slt_bg, stroke: 0.85pt + slt_s)
  content((3.82, 6.02), anchor: "center", small[无参数通道混洗（$G = 3, M = 3$）])
  content((3.82, 5.32), anchor: "center", tiny[分组逐点卷积输出 $(G, M)$])

  let bg_cols = (blue_bg, org_bg, grn_bg)
  let st_cols = (blue_s, org_s, grn_s)
  let cw = 0.56
  let gap = 0.14
  let x0 = 0.72

  // 源分组通道行 y = 4.25 .. 4.95
  for g in range(3) {
    for m in range(3) {
      let idx = g * 3 + m
      let lx = x0 + idx * (cw + gap) + (if g > 0 { g * 0.12 } else { 0 })
      rect((lx, 4.25), (lx + cw, 4.95), radius: 0.08, fill: bg_cols.at(g), stroke: 0.8pt + st_cols.at(g))
    }
  }

  // 转置重排连接线 (g, m) -> (m, g)
  for g in range(3) {
    for m in range(3) {
      let s_idx = g * 3 + m
      let d_idx = m * 3 + g
      let sx = x0 + s_idx * (cw + gap) + g * 0.12 + cw / 2
      let dx = x0 + d_idx * (cw + gap) + m * 0.12 + cw / 2
      line((sx, 4.25), (dx, 2.05), stroke: 0.75pt + st_cols.at(g), mark: arrow(st_cols.at(g)))
    }
  }

  // 混洗后通道行 y = 1.30 .. 2.00
  for m in range(3) {
    for g in range(3) {
      let idx = m * 3 + g
      let lx = x0 + idx * (cw + gap) + m * 0.12
      rect((lx, 1.30), (lx + cw, 2.00), radius: 0.08, fill: bg_cols.at(g), stroke: 0.8pt + st_cols.at(g))
    }
  }
  content((3.82, 0.65), anchor: "center", tiny[转置展平后各新组汇集全源组])

  // 右栏：ShuffleNetV2 二分等宽低访存块
  rect((8.15, 0), (16.15, 6.45), radius: 0.16, fill: slt_bg, stroke: 0.9pt + blue_s)
  content((12.15, 6.02), anchor: "center", small[ShuffleNetV2 二分等宽低访存块])

  box_node(draw, (9.45, 4.75), (14.85, 5.60), small[通道二分切分 $C / 2$ 与 $C / 2$], bg: blue_bg, c: blue_s)
  line((10.45, 4.75), (10.05, 4.10), stroke: 0.85pt + slt_s, mark: arrow(slt_s))
  line((13.65, 4.75), (13.65, 4.10), stroke: 0.85pt + grn_s, mark: arrow(grn_s))

  box_node(draw, (8.55, 2.40), (11.35, 4.10), small[左半直通\ 零算力复用], bg: white, c: slt_s)
  box_node(draw, (11.65, 2.40), (15.75, 4.10), small[右半等宽单路\ $1 times 1 -> 3 times 3 -> 1 times 1$\ $C_1 = C_2$ 最小访存], bg: grn_bg, c: grn_s)

  line((10.05, 2.40), (10.85, 1.65), stroke: 0.85pt + slt_s, mark: arrow(slt_s))
  line((13.65, 2.40), (13.35, 1.65), stroke: 0.85pt + grn_s, mark: arrow(grn_s))
  box_node(draw, (8.95, 0.55), (15.35, 1.65), small[通道拼接与混洗（免残差逐元素加）], bg: org_bg, c: org_s)
})
