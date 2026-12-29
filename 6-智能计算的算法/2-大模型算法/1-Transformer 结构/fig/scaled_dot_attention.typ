#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  box_node(draw, (0.0, 4.6), (2.5, 5.8), small[查询 $Q$ \ $T times d_k$], bg: white)
  box_node(draw, (0.0, 2.8), (2.5, 4.0), small[键 $K$ \ $T times d_k$], bg: white)
  box_node(draw, (0.0, 0.5), (2.5, 1.7), small[值 $V$ \ $T times d_v$], bg: white)

  box_node(draw, (3.2, 3.6), (6.3, 5.0), small[点积 $Q K^top$ \ 方差 $"Var" = d_k$])
  line((2.5, 5.1), (3.2, 4.6), stroke: 0.8pt + ink, mark: arrow(ink))
  line((2.5, 3.5), (3.2, 4.0), stroke: 0.8pt + ink, mark: arrow(ink))

  box_node(draw, (7.0, 3.6), (10.5, 5.0), small[除以 $sqrt(d_k)$ 缩放 \ 还原 $"Var" = 1$], hi: true)
  line((6.3, 4.3), (7.0, 4.3), stroke: 0.8pt + accent, mark: arrow(accent))

  box_node(draw, (7.0, 1.9), (10.5, 3.1), small[加因果掩码 $M$ \ 逐行 Softmax], warn: true)
  line((8.75, 3.6), (8.75, 3.1), stroke: 0.8pt + accent, mark: arrow(accent))

  box_node(draw, (7.0, 0.4), (10.5, 1.5), small[加权聚合 $P V$ \ 输出 $T times d_v$], hi: true)
  line((8.75, 1.9), (8.75, 1.5), stroke: 0.8pt + ink, mark: arrow(ink))
  line((2.5, 0.95), (7.0, 0.95), stroke: 0.8pt + ink, mark: arrow(ink))

  // 右侧 4x4 因果掩码与注意力权重矩阵
  let ox = 11.8
  let oy = 1.4
  let cs = 1.05
  content((ox + 2 * cs, 6.05), anchor: "center", small[下三角因果掩码与归一化权重])
  for i in range(4) {
    content((ox + (i + 0.5) * cs, oy + 4 * cs + 0.25), anchor: "center", tiny[$k_#(i+1)$])
    content((ox - 0.32, oy + (3.5 - i) * cs), anchor: "center", tiny[$q_#(i+1)$])
  }
  for r in range(4) {
    for c in range(4) {
      let ok = c <= r
      let x0 = ox + c * cs
      let y0 = oy + (3 - r) * cs
      rect((x0, y0), (x0 + cs, y0 + cs),
        fill: if ok { accent.lighten(84%) } else { bad.lighten(90%) },
        stroke: 0.65pt + ink.lighten(30%))
      content((x0 + cs / 2, y0 + cs / 2), anchor: "center",
        tiny(if ok { [$p_(#(r+1)#(c+1))$] } else { [$-infinity$] }))
    }
  }
  line((ox, 1.95), (10.5, 2.5), stroke: (paint: bad, thickness: 0.75pt, dash: "dashed"), mark: arrow(bad))
  content((ox + 2 * cs, 0.72), anchor: "center", tiny(text(fill: bad)[$j > i$ 置 $-infinity$，指数映射归零]))
})
