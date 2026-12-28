// 6.2.3 选择性状态空间 Mamba 离散状态扫描与现代线性加全注意力交错混合架构图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // ================ 左侧 选择性状态空间 Mamba / S6 ================
  rect((0.0, 0.0), (8.52, 5.58), radius: 0.12, fill: white, stroke: 0.8pt + ink.lighten(30%))
  content((4.26, 5.24), anchor: "center", small[*（a）选择性状态空间模型（Mamba / S6）数据流*])

  unit(draw, (0.24, 2.28), (1.44, 3.26), tiny[*当前输入* \ $x_t in RR^d$], bg: grey, w: 0.75pt)

  // 上分支 动态投影生成选择性参数
  unit(draw, (1.82, 3.68), (4.76, 4.80),
    tiny[*输入依赖动态投影* \ $Delta_t = "Softplus"(W_Delta x_t)$ \ 动态生成 $B_t, C_t$],
    bg: gold.lighten(88%), c: gold, w: 0.75pt)
  line((0.84, 3.26), (0.84, 4.24), stroke: 0.7pt + gold)
  line((0.84, 4.24), (1.82, 4.24), stroke: 0.7pt + gold, mark: arrow(gold))

  // 中间 零阶保持离散化
  unit(draw, (1.82, 2.15), (4.76, 3.32),
    tiny[*零阶保持离散化* \ $overline(A)_t = exp(Delta_t A)$ \ $overline(B)_t = A^(-1)(overline(A)_t - I) B_t$],
    new: true, w: 0.8pt)
  line((1.44, 2.75), (1.82, 2.75), stroke: 0.75pt + ink, mark: arrow(ink))
  line((3.29, 3.68), (3.29, 3.32), stroke: 0.7pt + gold, mark: arrow(gold))

  // 右侧双执行模式 并行关联扫描 vs O(1) 循环解码
  unit(draw, (5.12, 3.62), (8.28, 4.80),
    tiny[*训练期对数深度并行扫描* \ 结合算子 $(a_2, u_2) compose (a_1, u_1)$ \ 片上融合扫描免显存落盘],
    new: true, w: 0.8pt)

  unit(draw, (5.12, 2.08), (8.28, 3.26),
    tiny[*解码期 $O(1)$ 状态递推* \ $h_t = overline(A)_t h_(t-1) + overline(B)_t x_t$ \ 固定隐状态维度零缓存增长],
    bg: grey.lighten(30%), c: ink, w: 0.75pt)

  line((4.76, 2.95), (5.12, 4.16), stroke: 0.7pt + accent, mark: arrow(accent))
  line((4.76, 2.62), (5.12, 2.65), stroke: 0.7pt + ink, mark: arrow(ink))

  unit(draw, (0.24, 0.24), (8.28, 1.56),
    tiny[*选择性门控输出* $y_t = C_t h_t$ \ 大步长 $Delta_t$ 衰减旧状态并写入新关键信息 \ 小步长 $Delta_t$ 冻结隐状态以跨越无关噪声],
    bg: accent.lighten(93%), c: accent, w: 0.75pt)
  line((6.70, 2.08), (6.70, 1.56), stroke: 0.75pt + accent, mark: arrow(accent))

  // ================ 右侧 交错混合骨干架构 ================
  rect((8.78, 0.0), (14.00, 5.58), radius: 0.12, fill: white, stroke: 0.85pt + accent)
  content((11.39, 5.24), anchor: "center", small(text(fill: accent)[*（b）交错混合骨干（如 3 比 1）*]))

  let layers = (
    (0.42, false, [线性层 1（Mamba / DeltaNet）]),
    (1.40, false, [线性层 2（Mamba / DeltaNet）]),
    (2.38, false, [线性层 3（Mamba / DeltaNet）]),
    (3.46, true,  [全注意力层 4（GQA / MLA）]),
  )

  for (yb, is_full, label) in layers {
    unit(draw, (9.04, yb), (13.74, yb + 0.72),
      tiny[#if is_full { text(fill: warn)[*#label*] } else { text(fill: accent)[*#label*] }],
      bg: if is_full { warn.lighten(90%) } else { accent.lighten(90%) },
      c: if is_full { warn } else { accent },
      w: 0.8pt)
  }

  for k in range(3) {
    let y_from = layers.at(k).at(0) + 0.72
    let y_to = layers.at(k + 1).at(0)
    line((11.39, y_from), (11.39, y_to), stroke: 0.7pt + ink, mark: arrow(ink))
  }

  content((11.39, 4.62), anchor: "center",
    tiny[多数线性层承担低成本长程状态压缩 \ 少数全注意力层保障无损精确检索])
})
