// 7.4.1 双对数屋顶线模型与两类算子瓶颈优化方向
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  let ox = 2.1
  let oy = 1.3
  let aw = 13.8
  let ah = 6.2
  let rx = 8.8
  let ry = 6.3

  // 左右瓶颈分区底色
  rect((ox, oy), (rx, ry), fill: bg_orange.lighten(35%), stroke: none)
  rect((rx, oy), (ox + aw - 0.3, ry), fill: bg_blue.lighten(35%), stroke: none)

  // 屋顶斜坡与算力平顶
  line((ox, oy + 0.7), (rx, ry), stroke: 2.0pt + c_orange)
  line((rx, ry), (ox + aw - 0.3, ry), stroke: 2.0pt + c_blue)
  line((rx, oy), (rx, ry), stroke: (paint: c_grey, thickness: 0.9pt, dash: "dashed"))

  // 坐标轴
  line((ox, oy), (ox + aw, oy), stroke: 1.0pt + ink, mark: arrow(ink))
  line((ox, oy), (ox, oy + ah), stroke: 1.0pt + ink, mark: arrow(ink))

  content((ox + aw / 2, 0.45), anchor: "center", [算术强度 $I = W \/ Q$（FLOP/Byte，对数刻度）])
  content((0.95, oy + ah / 2), anchor: "center", align(center)[可达\ 算力\ 吞吐\ （对数）])

  // 拐点与两条屋顶标注
  circle((rx, ry), radius: 0.12, fill: ink, stroke: none)
  box_node(draw, (rx - 2.9, ry + 0.28), (rx + 2.9, ry + 1.08),
    small[平衡拐点 $I_"ridge" = Pi_"peak" \/ B_"peak" = 156$], tone: "grey")

  content((ox + 2.55, oy + 3.25), anchor: "center",
    small(text(fill: c_orange)[带宽斜坡 $I times B_"peak"$（2.0 TB/s）]))
  content((rx + 3.40, ry - 0.45), anchor: "center",
    small(text(fill: c_blue)[峰值算力平顶 $Pi_"peak"$（312 TFLOP/s）]))

  // 左侧访存受限算子与两条优化路径
  let mx = ox + 1.40
  let my = oy + 1.18
  circle((mx, my), radius: 0.11, fill: c_orange, stroke: none)
  line((mx, my + 0.14), (mx, my + 0.95), stroke: 1.0pt + c_orange, mark: arrow(c_orange))
  line((mx + 0.14, my + 0.08), (mx + 1.95, my + 1.45), stroke: 1.0pt + c_orange, mark: arrow(c_orange))

  box_node(draw, (ox + 0.25, oy + 0.18), (rx - 0.25, oy + 0.92),
    small[向量加、归一化与单步解码 GEMV], tone: "orange", bg: white)
  box_node(draw, (ox + 1.35, oy + 3.80), (rx - 0.30, oy + 5.00),
    small[合并向量访存贴紧斜坡\ 跨算子融合推高强度 $I$], tone: "orange")

  // 右侧计算受限算子与冲顶路径
  let cx = rx + 3.40
  let cy = oy + 2.55
  circle((cx, cy), radius: 0.11, fill: c_blue, stroke: none)
  line((cx, cy + 0.14), (cx, ry - 0.80), stroke: 1.1pt + c_blue, mark: arrow(c_blue))

  box_node(draw, (rx + 0.35, oy + 0.18), (ox + aw - 0.35, oy + 0.92),
    small[大批量 GEMM 与常规二维卷积], tone: "blue", bg: white)
  box_node(draw, (rx + 0.35, oy + 1.18), (ox + aw - 0.35, oy + 2.32),
    small[多级分块维持片上复用\ 张量化与双缓冲冲刺平顶], tone: "blue")
})
