// 6.1.3 耦合 L2 正则对比解耦 AdamW 数据流，以及单参数 16 字节显存账本。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左面板：耦合 L2 vs 解耦 AdamW (0..8.18, 0..5.75)
  rect((0, 0), (8.18, 5.75), radius: 0.10, fill: white, stroke: 0.8pt + ink)
  content((4.09, 5.38), anchor: "center", small[*耦合 $L_2$ 正则与解耦权重衰减 AdamW 的更新路径差异*])

  // 上半：耦合 L2 缺陷路径
  rect((0.22, 3.00), (7.96, 5.00), radius: 0.08, fill: warn.lighten(95%), stroke: 0.7pt + warn)
  content((4.09, 4.74), anchor: "center", tiny(text(fill: warn)[*Adam 耦合 $L_2$ 正则（正则项混入梯度并被二阶矩稀释）*]))

  unit(draw, (0.40, 3.22), (2.52, 4.42),
    tiny[混合梯度 \ $tilde(g)_t = g_t + lambda theta_(t - 1)$], bg: white, c: warn, w: 0.7pt)
  line((2.52, 3.82), (2.86, 3.82), stroke: 0.8pt + warn, mark: arrow(warn))

  unit(draw, (2.86, 3.22), (5.12, 4.42),
    tiny[一阶与二阶矩统计 \ $m_t, v_t <- tilde(g)_t, tilde(g)_t^2$], bg: white, c: warn, w: 0.7pt)
  line((5.12, 3.82), (5.46, 3.82), stroke: 0.8pt + warn, mark: arrow(warn))

  unit(draw, (5.46, 3.22), (7.80, 4.42),
    tiny[高梯度通道衰减失灵 \ $- eta (hat(m)_t) / (sqrt(hat(v)_t) + epsilon)$], bg: white, c: warn, w: 0.7pt)

  // 下半：解耦 AdamW 路径
  rect((0.22, 0.22), (7.96, 2.76), radius: 0.08, fill: accent.lighten(94%), stroke: 0.75pt + accent)
  content((4.09, 2.50), anchor: "center", tiny(text(fill: accent)[*解耦权重衰减 AdamW（纯梯度统计与均匀比例衰减分离）*]))

  unit(draw, (0.40, 1.24), (2.34, 2.22),
    tiny[纯损失梯度 \ $g_t = nabla L(theta_(t - 1))$], bg: white, c: accent, w: 0.7pt)
  line((2.34, 1.73), (2.68, 1.73), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (2.68, 1.24), (4.88, 2.22),
    tiny[纯净矩估计与校正 \ $hat(m)_t / (sqrt(hat(v)_t) + epsilon)$], bg: white, c: accent, w: 0.7pt)
  line((4.88, 1.73), (5.26, 1.73), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (0.40, 0.36), (4.88, 1.04),
    tiny[独立比例衰减 $- eta lambda theta_(t - 1)$（绕开分母 $sqrt(hat(v)_t)$）], bg: white, c: ok_col, w: 0.7pt)
  line((4.88, 0.70), (6.54, 0.70), stroke: 0.8pt + ok_col)
  line((6.54, 0.70), (6.54, 1.00), stroke: 0.8pt + ok_col, mark: arrow(ok_col))

  unit(draw, (5.26, 1.00), (7.80, 2.26),
    tiny[*参数更新合流* \ $theta_t = (1 - eta lambda) theta_(t - 1)$ \ $- eta hat(m)_t / (sqrt(hat(v)_t) + epsilon)$],
    new: true, w: 0.8pt)

  // 右面板：混合精度 AdamW 单参数 16 字节显存账本 (8.46..14.20, 0..5.75)
  let rx0 = 8.46
  let rx1 = 14.20
  rect((rx0, 0), (rx1, 5.75), radius: 0.10, fill: white, stroke: 0.8pt + ink)
  content(((rx0 + rx1) / 2, 5.38), anchor: "center", small[*混合精度单参数 16 字节显存账本*])

  let bx0 = 8.68
  let bx1 = 13.98
  let y_base = 1.44

  unit(draw, (bx0, y_base), (bx1, y_base + 0.84),
    tiny[*FP32 二阶矩状态 $v$（4 字节）*], new: true, w: 0.75pt)
  unit(draw, (bx0, y_base + 0.88), (bx1, y_base + 1.72),
    tiny[*FP32 一阶动量状态 $m$（4 字节）*], new: true, w: 0.75pt)
  unit(draw, (bx0, y_base + 1.76), (bx1, y_base + 2.60),
    tiny[*FP32 主权重副本（4 字节，防小步舍入）*], bg: accent.lighten(82%), c: accent, w: 0.75pt)
  unit(draw, (bx0, y_base + 2.64), (bx1, y_base + 3.08),
    tiny[BF16 / FP16 反向梯度（2 字节）], bg: grey, c: ink, w: 0.7pt)
  unit(draw, (bx0, y_base + 3.12), (bx1, y_base + 3.56),
    tiny[BF16 / FP16 前向权重（2 字节）], bg: grey.lighten(30%), c: ink, w: 0.7pt)

  unit(draw, (bx0, 0.20), (bx1, 1.28),
    align(center)[#tiny[*70 亿参数模型静态显存核算* \ 半精度推理仅需权重 *14 GB* \ 训练需 $7 times 16 =$ *112 GB*（超单卡 80 GB）]],
    bg: warn.lighten(93%), c: warn, w: 0.75pt)
})
