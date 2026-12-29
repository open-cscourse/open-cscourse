#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  content((2.2, 6.95), anchor: "center", small[早期 Post-Norm])
  box_node(draw, (0.3, 0.3), (4.1, 1.1), tiny[输入 $x_l$], bg: white)
  box_node(draw, (0.6, 1.7), (3.8, 2.6), tiny[子层变换 $F_l(x_l)$])
  line((2.2, 1.1), (2.2, 1.7), stroke: 0.75pt + ink, mark: arrow(ink))
  circle((2.2, 3.25), radius: 0.22, fill: white, stroke: 0.8pt + ink)
  content((2.2, 3.25), anchor: "center", small[$+$])
  line((2.2, 2.6), (2.2, 3.03), stroke: 0.75pt + ink)
  line((0.9, 1.1), (0.9, 3.25), (1.98, 3.25), stroke: 0.75pt + ink, mark: arrow(ink))
  line((2.2, 3.47), (2.2, 4.0), stroke: 0.75pt + bad, mark: arrow(bad))
  box_node(draw, (0.2, 4.0), (4.2, 5.15), tiny[主干横亘 LayerNorm \ 深层梯度连乘易衰减], warn: true)

  content((8.9, 6.95), anchor: "center", small[现代 Pre-RMSNorm 块])
  let rx = 5.5
  let cx = 9.1
  line((rx, 0.7), (rx, 6.3), stroke: 1.2pt + ok_col, mark: arrow(ok_col))
  content((rx - 0.38, 3.5), anchor: "center", angle: 90deg, tiny(text(fill: ok_col)[恒等梯度主干 $I$]))

  box_node(draw, (6.8, 0.8), (11.4, 1.55), tiny[前置 RMSNorm], bg: white)
  box_node(draw, (6.8, 1.85), (11.4, 2.65), tiny[因果多头自注意力 ($4 d_"model"^2$)], hi: true)
  line((rx, 1.18), (6.8, 1.18), stroke: 0.75pt + ink, mark: arrow(ink))
  line((cx, 1.55), (cx, 1.85), stroke: 0.75pt + ink, mark: arrow(ink))
  circle((rx, 3.05), radius: 0.22, fill: ok_col.lighten(88%), stroke: 0.85pt + ok_col)
  content((rx, 3.05), anchor: "center", small[$+$])
  line((cx, 2.65), (cx, 3.05), (rx + 0.22, 3.05), stroke: 0.75pt + ink, mark: arrow(ink))

  box_node(draw, (6.8, 3.55), (11.4, 4.30), tiny[前置 RMSNorm], bg: white)
  box_node(draw, (6.8, 4.60), (11.4, 5.45), tiny[SwiGLU 门控前馈 ($8 d_"model"^2$)], hi: true)
  line((rx, 3.92), (6.8, 3.92), stroke: 0.75pt + ink, mark: arrow(ink))
  line((cx, 4.30), (cx, 4.60), stroke: 0.75pt + ink, mark: arrow(ink))
  circle((rx, 5.85), radius: 0.22, fill: ok_col.lighten(88%), stroke: 0.85pt + ok_col)
  content((rx, 5.85), anchor: "center", small[$+$])
  line((cx, 5.45), (cx, 5.85), (rx + 0.22, 5.85), stroke: 0.75pt + ink, mark: arrow(ink))

  box_node(draw, (12.2, 2.8), (17.6, 6.4),
    tiny[SwiGLU 三矩阵门控前馈 \ \ $"SiLU"(x W_"gate") dot.o (x W_"up")$ \ 右乘下投影 $W_"down"$ \ \ 取 $d_"ff" = 8 / 3 d_"model"$ \ 参数精确保持 $8 d_"model"^2$], hi: true)
  line((11.4, 5.02), (12.2, 5.02), stroke: (paint: accent, thickness: 0.75pt, dash: "dashed"))

  box_node(draw, (12.2, 0.4), (17.6, 2.3),
    tiny[单层主体线性参数账本 \ $4 d_"model"^2 + 8 d_"model"^2 = 12 d_"model"^2$], ok: true)
})
