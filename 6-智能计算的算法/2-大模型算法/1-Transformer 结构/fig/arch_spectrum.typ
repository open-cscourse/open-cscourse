#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  let draw_grid(ox, oy, cs, causal) = {
    for r in range(4) {
      for c in range(4) {
        let vis = if causal { c <= r } else { true }
        let x0 = ox + c * cs
        let y0 = oy + (3 - r) * cs
        rect((x0, y0), (x0 + cs, y0 + cs),
          fill: if vis { accent.lighten(78%) } else { grey },
          stroke: 0.6pt + ink.lighten(30%))
      }
    }
  }

  // 1. 仅编码器
  content((2.4, 5.65), anchor: "center", small[仅编码器 (BERT)])
  draw_grid(0.9, 2.2, 0.75, false)
  box_node(draw, (0.3, 0.3), (4.5, 1.7),
    tiny[全连通双向可见矩阵 \ 随机遮盖 15% 词元填空], bg: white)

  // 2. 编码器-解码器
  content((8.8, 5.65), anchor: "center", small[编码器加解码器 (T5)])
  draw_grid(5.6, 2.55, 0.56, false)
  content((6.72, 2.15), anchor: "center", tiny[源端双向])
  line((7.95, 3.67), (9.55, 3.67), stroke: 0.85pt + bad, mark: arrow(bad))
  content((8.75, 4.15), anchor: "center", tiny(text(fill: bad)[交叉注意力]))
  draw_grid(9.65, 2.55, 0.56, true)
  content((10.77, 2.15), anchor: "center", tiny[目标因果])
  box_node(draw, (5.5, 0.3), (12.1, 1.7),
    tiny[源序列编码记忆供解码查询 \ 参数拆分至双塔与交叉子层], bg: white)

  // 3. 仅解码器
  content((15.2, 5.65), anchor: "center", small(text(fill: accent)[仅解码器 (GPT / Llama)]))
  draw_grid(13.7, 2.2, 0.75, true)
  box_node(draw, (12.9, 0.3), (17.5, 1.7),
    tiny[统一下三角因果掩码 \ 100% 位置自回归预测监督], hi: true)
})
