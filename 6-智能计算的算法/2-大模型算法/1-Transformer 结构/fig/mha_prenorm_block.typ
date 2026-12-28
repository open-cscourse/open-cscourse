// 6.2.1 缩放点积多头自注意力数据流与 Pre-Norm SwiGLU Transformer 块结构图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左面板 (0 .. 6.65): 缩放点积与多头自注意力内部数据流
  rect((0, 0), (6.65, 6.85), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((3.32, 6.50), anchor: "center", [*（a）缩放点积与多头自注意力数据流*])

  unit(draw, (1.30, 0.25), (5.35, 0.88),
    tiny[输入序列表示 $X in RR^(T times d_"model")$], bg: white)

  let p_xs = (0.40, 2.48, 4.56)
  let p_lbls = ([$Q_i$ 投影 \ $W_Q^((i))$], [$K_i$ 投影 \ $W_K^((i))$], [$V_i$ 投影 \ $W_V^((i))$])
  for idx in range(3) {
    let lx = p_xs.at(idx)
    unit(draw, (lx, 1.32), (lx + 1.68, 2.15), tiny(p_lbls.at(idx)), new: true)
    line((3.32, 0.88), (lx + 0.84, 1.32), stroke: 0.75pt + ink, mark: arrow(ink))
  }

  unit(draw, (0.40, 2.58), (4.16, 3.42),
    tiny[点积与温度缩放 $(Q_i K_i^top) / sqrt(d_k)$ \ 抑制方差膨胀防梯度饱和],
    bg: accent.lighten(92%), c: accent)
  line((1.24, 2.15), (1.75, 2.58), stroke: 0.75pt + accent, mark: arrow(accent))
  line((3.32, 2.15), (2.82, 2.58), stroke: 0.75pt + accent, mark: arrow(accent))

  unit(draw, (0.40, 3.82), (4.16, 4.62),
    tiny[因果掩码（上三角置 $-infinity$）\ 与逐行数值稳定 Softmax],
    bg: warn.lighten(93%), c: warn)
  line((2.28, 3.42), (2.28, 3.82), stroke: 0.75pt + accent, mark: arrow(accent))

  unit(draw, (1.00, 4.98), (5.65, 5.54),
    tiny[加权聚合 $A_i V_i$ 并拼接 $h$ 个并行注意力头], new: true)
  line((2.28, 4.62), (2.75, 4.98), stroke: 0.75pt + ink, mark: arrow(ink))
  line((5.40, 2.15), (5.40, 4.74), (4.55, 4.74), (4.55, 4.98), stroke: 0.75pt + ink, mark: arrow(ink))

  unit(draw, (1.25, 5.80), (5.40, 6.24),
    tiny[多头融合输出投影 $W_O in RR^(d_"model" times d_"model")$], bg: white)
  line((3.32, 5.54), (3.32, 5.80), stroke: 0.75pt + ink, mark: arrow(ink))

  // 右面板 (6.95 .. 13.92): 现代大模型 Pre-Norm + SwiGLU Transformer 块
  rect((6.95, 0), (13.92, 6.85), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((10.44, 6.50), anchor: "center", [*（b）现代 Pre-Norm + SwiGLU 层与参数账本*])

  let rx = 7.62
  let bx1 = 8.15
  let bx2 = 11.85
  let bcx = (bx1 + bx2) / 2

  unit(draw, (bx1, 0.25), (bx2, 0.80), tiny[第 $l - 1$ 层隐状态输入 $H^((l-1))$], bg: white)
  line((bcx, 0.80), (bcx, 1.15), stroke: 0.75pt + ink, mark: arrow(ink))
  line((bcx, 0.96), (rx, 0.96), (rx, 2.98), (bcx - 0.24, 2.98), stroke: 0.85pt + ok_col, mark: arrow(ok_col))
  content((rx - 0.22, 1.98), anchor: "center", angle: 90deg, tiny(text(fill: ok_col)[畅通残差恒等主干]))

  unit(draw, (bx1, 1.15), (bx2, 1.72), tiny[前置均方根归一化 RMSNorm], bg: white)
  line((bcx, 1.72), (bcx, 2.02), stroke: 0.75pt + ink, mark: arrow(ink))

  unit(draw, (bx1, 2.02), (bx2, 2.66), tiny[多头自注意力 MHA（含 RoPE）], new: true)
  line((bcx, 2.66), (bcx, 2.80), stroke: 0.75pt + ink)
  circle((bcx, 2.98), radius: 0.18, fill: ok_col.lighten(88%), stroke: 0.8pt + ok_col)
  content((bcx, 2.98), anchor: "center", small[$+$])

  line((bcx, 3.16), (bcx, 3.55), stroke: 0.75pt + ink, mark: arrow(ink))
  line((bcx, 3.33), (rx, 3.33), (rx, 5.46), (bcx - 0.24, 5.46), stroke: 0.85pt + ok_col, mark: arrow(ok_col))

  unit(draw, (bx1, 3.55), (bx2, 4.12), tiny[前置均方根归一化 RMSNorm], bg: white)
  line((bcx, 4.12), (bcx, 4.42), stroke: 0.75pt + ink, mark: arrow(ink))

  unit(draw, (bx1, 4.42), (bx2, 5.14),
    tiny[SwiGLU 门控前馈子层 \ $"SiLU"(x W_"gate") dot.o (x W_"up") W_"down"$], new: true)
  line((bcx, 5.14), (bcx, 5.28), stroke: 0.75pt + ink)
  circle((bcx, 5.46), radius: 0.18, fill: ok_col.lighten(88%), stroke: 0.8pt + ok_col)
  content((bcx, 5.46), anchor: "center", small[$+$])

  line((bcx, 5.64), (bcx, 5.82), stroke: 0.75pt + ink, mark: arrow(ink))
  unit(draw, (bx1, 5.82), (bx2, 6.24), tiny[第 $l$ 层隐状态输出 $H^((l))$], bg: white)

  // 右侧参数量注释卡片 (12.02 .. 13.76) 留足上下边距
  unit(draw, (12.02, 4.12), (13.76, 5.62),
    tiny[*前馈层参数*\ 三矩阵门控\ $d_"ff" approx 8/3 d_"model"$\ 占 $8 d_"model"^2$], bg: accent.lighten(93%), c: accent)
  unit(draw, (12.02, 2.15), (13.76, 3.45),
    tiny[*注意力参数*\ 四矩阵投影\ 占 $4 d_"model"^2$], bg: accent.lighten(93%), c: accent)
  unit(draw, (12.02, 0.30), (13.76, 1.75),
    tiny[*单层总账本*\ 主体线性层\ 精确汇聚为\ $12 d_"model"^2$], bg: warn.lighten(93%), c: warn)
})
