#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  box_node(draw, (1.2, 0.2), (10.2, 1.1), small[输入隐状态 $X in RR^(T times d_"model")$], bg: white)

  let hx = (0.1, 3.85, 7.85)
  let hlbl = (
    [第 $1$ 头子空间 \ 投影 $Q_1, K_1, V_1$ \ 宽 $d_k = d_"model" slash h$],
    [第 $2$ 头子空间 \ 投影 $Q_2, K_2, V_2$ \ 宽 $d_k = d_"model" slash h$],
    [第 $h$ 头子空间 \ 投影 $Q_h, K_h, V_h$ \ 宽 $d_k = d_"model" slash h$],
  )
  for idx in range(3) {
    let lx = hx.at(idx)
    box_node(draw, (lx, 1.8), (lx + 3.35, 3.6), tiny(hlbl.at(idx)), hi: true)
    line((5.7, 1.1), (lx + 1.67, 1.8), stroke: 0.75pt + ink, mark: arrow(ink))
    line((lx + 1.67, 3.6), (5.7, 4.3), stroke: 0.75pt + accent, mark: arrow(accent))
  }
  content((7.52, 2.7), anchor: "center", small[$dots.c$])

  box_node(draw, (0.8, 4.3), (10.6, 5.2), small[特征维拼接 $"Concat"("head"_1, dots, "head"_h) in RR^(T times d_"model")$])
  line((5.7, 5.2), (5.7, 5.7), stroke: 0.8pt + ink, mark: arrow(ink))
  box_node(draw, (1.4, 5.7), (10.0, 6.6), small[输出融合投影 $W_O in RR^(d_"model" times d_"model")$], hi: true)

  box_node(draw, (11.7, 3.7), (17.6, 6.4),
    small[参数量精确账本 \ \ $W_Q, W_K, W_V, W_O$ \ 四张 $d_"model" times d_"model"$ 方阵 \ 合计 $4 d_"model"^2$], hi: true)

  box_node(draw, (11.7, 0.4), (17.6, 3.2),
    small[浮点乘加算力账本 \ \ 线性投影 $8 T d_"model"^2$ \ 注意力矩阵 $4 T^2 d_"model"$ \ 与单头全维计算量相同], bg: white)
})
