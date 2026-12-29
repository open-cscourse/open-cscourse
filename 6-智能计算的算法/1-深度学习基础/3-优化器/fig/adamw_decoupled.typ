#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // Left panel: Coupled L2 dilution vs AdamW decoupled weight decay (0..10.6, 0..6.8)
  rect((0, 0), (10.6, 6.8), radius: 0.14, fill: white, stroke: 0.8pt + ink)
  content((5.30, 6.34), anchor: "center", small[*耦合 $L_2$ 正则稀释对比 AdamW 解耦权重衰减*])

  // Top lane: Coupled L2
  rect((0.30, 3.68), (10.30, 5.90), radius: 0.10, fill: bad.lighten(95%), stroke: 0.7pt + bad)
  content((5.30, 5.58), anchor: "center", tiny(text(fill: bad)[*耦合 $L_2$ 路径（正则项混入梯度并被二阶矩稀释）*]))

  unit(draw, (0.52, 3.90), (3.48, 5.22),
    tiny[混合梯度 \ $g_t + lambda theta_(t - 1)$], bg: white, c: bad, w: 0.7pt)
  line((3.48, 4.56), (3.88, 4.56), stroke: 0.8pt + bad, mark: arrow(bad))

  unit(draw, (3.88, 3.90), (6.72, 5.22),
    tiny[污染矩状态 \ $m_t, v_t$], bg: white, c: bad, w: 0.7pt)
  line((6.72, 4.56), (7.12, 4.56), stroke: 0.8pt + bad, mark: arrow(bad))

  unit(draw, (7.12, 3.90), (10.08, 5.22),
    tiny[高梯度衰减微弱 \ $- eta lambda theta / sqrt(hat(v)_t)$], bg: white, c: bad, w: 0.7pt)

  // Bottom lane: Decoupled AdamW
  rect((0.30, 0.30), (10.30, 3.36), radius: 0.10, fill: accent.lighten(94%), stroke: 0.75pt + accent)
  content((5.30, 3.04), anchor: "center", tiny(text(fill: accent)[*AdamW 解耦路径（纯梯度统计与比例衰减分离）*]))

  unit(draw, (0.52, 1.56), (3.38, 2.68),
    tiny[纯损失梯度 \ $g_t = nabla L$], bg: white, c: accent, w: 0.7pt)
  line((3.38, 2.12), (3.78, 2.12), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (3.78, 1.56), (6.68, 2.68),
    tiny[纯净自适应项 \ $hat(m)_t / (sqrt(hat(v)_t) + epsilon)$], bg: white, c: accent, w: 0.7pt)
  line((6.68, 2.12), (7.10, 2.12), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (0.52, 0.52), (6.68, 1.32),
    tiny[独立比例衰减 $- eta lambda theta_(t - 1)$（绕开 $sqrt(hat(v)_t)$）], bg: white, c: ok_col, w: 0.7pt)
  line((6.68, 0.92), (7.10, 0.92), stroke: 0.8pt + ok_col, mark: arrow(ok_col))

  unit(draw, (7.10, 0.52), (10.08, 2.68),
    tiny[*参数更新合流* \ $(1 - eta lambda) theta_(t - 1)$ \ $- eta hat(m)_t / (sqrt(hat(v)_t) + epsilon)$],
    new: true, w: 0.8pt)

  // Right panel: Mixed-precision 16-byte static memory ledger (11.05..17.5, 0..6.8)
  let rx0 = 11.05
  let rx1 = 17.50
  rect((rx0, 0), (rx1, 6.8), radius: 0.14, fill: white, stroke: 0.8pt + ink)
  content(((rx0 + rx1) / 2, 6.34), anchor: "center", small[*单参数 16 B 静态显存账本*])

  let bx0 = 11.38
  let bx1 = 17.17
  unit(draw, (bx0, 5.14), (bx1, 5.82), tiny[BF16 前向权重（2 B）], bg: grey, c: ink, w: 0.7pt)
  unit(draw, (bx0, 4.38), (bx1, 5.06), tiny[BF16 反向梯度（2 B）], bg: grey, c: ink, w: 0.7pt)
  unit(draw, (bx0, 3.40), (bx1, 4.28), tiny[*FP32 主权重副本（4 B）*], bg: accent.lighten(84%), c: accent, w: 0.75pt)
  unit(draw, (bx0, 2.42), (bx1, 3.30), tiny[*FP32 一阶动量 $m$（4 B）*], new: true, w: 0.75pt)
  unit(draw, (bx0, 1.44), (bx1, 2.32), tiny[*FP32 二阶矩 $v$（4 B）*], new: true, w: 0.75pt)

  unit(draw, (bx0, 0.30), (bx1, 1.24),
    tiny[#text(fill: bad)[*70 亿参数模型静态总计 112 GB*] \ 优化器状态占 84 GB（超单卡 80 GB）],
    bg: bad.lighten(93%), c: bad, w: 0.75pt)
})
