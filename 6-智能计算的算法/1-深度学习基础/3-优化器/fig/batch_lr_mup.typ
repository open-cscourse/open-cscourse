// 6.1.3 临界批大小吞吐边界、预热余弦退火调度与最大更新参数化跨宽度迁移。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let cw = 4.40
  let gap = 0.50
  let W = 3 * cw + 2 * gap  // 14.20 cm

  // 面板 1：临界批大小 B_crit (0..4.40)
  rect((0, 0), (cw, 5.45), radius: 0.10, fill: white, stroke: 0.8pt + ink)
  content((cw / 2, 5.06), anchor: "center", small[*临界批大小与并行收益边界*])

  let ox1 = 0.66
  let oy1 = 1.54
  line((ox1, oy1), (cw - 0.28, oy1), stroke: 0.7pt + ink, mark: arrow(ink))
  line((ox1, oy1), (ox1, 4.58), stroke: 0.7pt + ink, mark: arrow(ink))
  content((cw / 2 + 0.18, 1.18), anchor: "center", tiny[批大小 $B$（对数刻度）])
  content((ox1 + 0.12, 4.54), anchor: "west", tiny[收敛所需步数 $S(B)$])

  bezier((0.88, 4.26), (2.38, 2.42), (1.38, 3.60), (1.92, 2.80), stroke: 1.15pt + accent)
  bezier((2.38, 2.42), (3.98, 1.96), (2.88, 2.06), (3.42, 1.98), stroke: 1.15pt + warn)

  line((2.38, oy1), (2.38, 3.98), stroke: (paint: ink.lighten(30%), thickness: 0.65pt, dash: "dashed"))
  circle((2.38, 2.42), radius: 0.08, fill: accent, stroke: none)
  content((2.38, 4.18), anchor: "center", tiny[*$B_"crit" approx B_"noise"$*])
  line((ox1, 1.92), (3.98, 1.92), stroke: (paint: warn.lighten(30%), thickness: 0.55pt, dash: "dotted"))
  content((3.52, 2.22), anchor: "center", tiny(text(fill: warn)[步数下界 $S_min$]))

  unit(draw, (0.22, 0.18), (cw - 0.22, 0.96),
    tiny[$B << B_"crit"$ 扩批近似线性减步数 \ $B >> B_"crit"$ 噪声耗尽且算力浪费],
    bg: grey.lighten(35%), c: ink, w: 0.65pt)

  // 面板 2：线性预热加余弦退火调度 (4.90..9.30)
  let x2 = cw + gap
  rect((x2, 0), (x2 + cw, 5.45), radius: 0.10, fill: white, stroke: 0.8pt + ink)
  content((x2 + cw / 2, 5.06), anchor: "center", small[*线性预热与余弦退火调度*])

  let ox2 = x2 + 0.62
  let oy2 = 1.54
  line((ox2, oy2), (x2 + cw - 0.28, oy2), stroke: 0.7pt + ink, mark: arrow(ink))
  line((ox2, oy2), (ox2, 4.58), stroke: 0.7pt + ink, mark: arrow(ink))
  content((x2 + cw / 2 + 0.15, 1.18), anchor: "center", tiny[训练迭代步 $t$])
  content((ox2 + 0.10, 4.54), anchor: "west", tiny[学习率 $eta_t$])

  let wx = ox2 + 0.78
  let py = 4.06
  line((ox2, oy2), (wx, py), stroke: 1.15pt + ok_col)
  line((wx, oy2), (wx, py), stroke: (paint: ok_col, thickness: 0.6pt, dash: "dashed"))
  bezier((wx, py), (x2 + cw - 0.42, 1.82), (wx + 0.85, py), (x2 + cw - 1.25, 1.82), stroke: 1.15pt + accent)

  content((wx + 0.15, 4.26), anchor: "center", tiny(text(fill: ok_col)[峰值 $eta_max$]))
  content((wx + 0.05, 1.72), anchor: "west", tiny[$T_"warm"$])
  content((x2 + cw - 0.56, 2.12), anchor: "center", tiny[$eta_min$])

  unit(draw, (x2 + 0.22, 0.18), (x2 + cw - 0.22, 0.96),
    tiny[预热期保护初期高方差二阶矩 \ 余弦退火平滑收拢末期参数抖动],
    bg: accent.lighten(92%), c: accent, w: 0.65pt)

  // 面板 3：标准参数化 SP vs 最大更新参数化 muP (9.80..14.20)
  let x3 = 2 * (cw + gap)
  rect((x3, 0), (x3 + cw, 5.45), radius: 0.10, fill: white, stroke: 0.8pt + ink)
  content((x3 + cw / 2, 5.06), anchor: "center", small[*最大更新参数化 $mu"P"$ 跨规模迁移*])

  let ox3 = x3 + 0.62
  let oy3 = 1.54
  line((ox3, oy3), (x3 + cw - 0.28, oy3), stroke: 0.7pt + ink, mark: arrow(ink))
  line((ox3, oy3), (ox3, 4.58), stroke: 0.7pt + ink, mark: arrow(ink))
  content((x3 + cw / 2 + 0.15, 1.18), anchor: "center", tiny[基础学习率 $eta_"base"$（对数）])
  content((ox3 + 0.10, 4.54), anchor: "west", tiny[验证损失])

  let opt_x = x3 + 2.74
  line((opt_x, oy3), (opt_x, 4.28), stroke: (paint: accent, thickness: 0.7pt, dash: "dashed"))
  content((opt_x + 0.10, 4.44), anchor: "center", tiny(text(fill: accent)[*对齐最优 $eta^*$*]))

  // 窄模型曲线
  bezier((x3 + 1.65, 3.82), (opt_x, 2.58), (x3 + 2.08, 2.88), (opt_x - 0.30, 2.58), stroke: 1.0pt + ink)
  bezier((opt_x, 2.58), (x3 + 3.84, 3.92), (opt_x + 0.32, 2.58), (x3 + 3.48, 3.12), stroke: 1.0pt + ink)
  content((x3 + 3.64, 4.06), anchor: "center", tiny[窄模型])

  // muP 宽模型曲线
  bezier((x3 + 1.68, 3.48), (opt_x, 1.86), (x3 + 2.12, 2.28), (opt_x - 0.30, 1.86), stroke: 1.2pt + accent)
  bezier((opt_x, 1.86), (x3 + 3.82, 3.56), (opt_x + 0.32, 1.86), (x3 + 3.44, 2.48), stroke: 1.2pt + accent)
  content((opt_x + 0.74, 1.78), anchor: "center", tiny(text(fill: accent)[*$mu"P"$ 宽模型*]))

  // SP 宽模型谷底左移示意
  let sp_x = x3 + 1.38
  bezier((x3 + 0.80, 3.38), (sp_x, 2.18), (x3 + 1.00, 2.46), (sp_x - 0.18, 2.18), stroke: (paint: warn, thickness: 0.95pt, dash: "densely-dashed"))
  bezier((sp_x, 2.18), (x3 + 2.14, 3.65), (sp_x + 0.20, 2.18), (x3 + 1.84, 2.80), stroke: (paint: warn, thickness: 0.95pt, dash: "densely-dashed"))
  content((x3 + 1.46, 3.96), anchor: "center", tiny(text(fill: warn)[SP 宽模型左移]))

  unit(draw, (x3 + 0.22, 0.18), (x3 + cw - 0.22, 0.96),
    tiny[隐藏层学习率按宽度 $1 / d$ 缩放 \ 窄代理模型调参零样本迁至大模型],
    new: true, w: 0.7pt)
})
