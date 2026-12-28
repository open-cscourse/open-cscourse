// 6.2.5 PPO 比率截断目标与省去评论家网络的 GRPO 组内相对优势对比图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左半幅：PPO 评论家优势与非对称比率截断
  rect((0, 0.10), (6.65, 6.50), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((3.32, 6.20), anchor: "center", small[*PPO 价值评论家优势与非对称比率截断*])

  unit(draw, (0.25, 4.58), (3.10, 5.85),
    [*单条采样轨迹* $y$ \ #tiny[词元比率 $r_t = pi_theta / pi_(theta_"old")$]], bg: white)

  unit(draw, (3.50, 4.58), (6.40, 5.85),
    [*评论家* $V_psi (s_t)$ \ #tiny[可训练（$16 P$ 字节）\ 时序差分递推 $hat(A)_t$]], bg: warn.lighten(92%), c: warn)

  line((3.10, 5.21), (3.50, 5.21), stroke: 0.8pt + warn, mark: arrow(warn))

  rect((0.25, 1.58), (6.40, 4.30), radius: 0.10, fill: white, stroke: 0.75pt + ink)
  content((3.32, 4.02), anchor: "center", tiny[*替代目标 $min(r_t hat(A)_t, "clip"(r_t, 1 - epsilon, 1 + epsilon) hat(A)_t)$*])

  // 左小图：A > 0
  line((0.58, 1.98), (2.98, 1.98), stroke: 0.65pt + ink, mark: arrow(ink))
  line((0.78, 1.82), (0.78, 3.55), stroke: 0.65pt + ink, mark: arrow(ink))
  line((0.88, 2.12), (2.10, 3.25), (2.88, 3.25), stroke: 1.2pt + accent)
  line((2.10, 1.98), (2.10, 3.25), stroke: (paint: warn, thickness: 0.65pt, dash: "dashed"))
  content((1.85, 3.55), anchor: "center", tiny(text(fill: accent)[*正优势 $hat(A)_t > 0$*]))
  content((2.10, 1.75), anchor: "center", tiny[$1 + epsilon$])
  content((2.52, 2.95), anchor: "center", tiny(text(fill: warn)[阻断推高]))

  // 右小图：A < 0
  line((3.48, 3.25), (5.98, 3.25), stroke: 0.65pt + ink, mark: arrow(ink))
  line((3.68, 1.82), (3.68, 3.55), stroke: 0.65pt + ink, mark: arrow(ink))
  line((3.78, 2.25), (4.58, 2.25), (5.78, 3.15), stroke: 1.2pt + warn)
  line((4.58, 2.25), (4.58, 3.25), stroke: (paint: warn, thickness: 0.65pt, dash: "dashed"))
  content((4.88, 3.55), anchor: "center", tiny(text(fill: warn)[*负优势 $hat(A)_t < 0$*]))
  content((4.58, 3.41), anchor: "center", tiny[$1 - epsilon$])
  content((4.18, 1.96), anchor: "center", tiny(text(fill: warn)[阻断打压]))

  unit(draw, (0.25, 0.28), (6.40, 1.35),
    [*评论家开销与拟合瓶颈* \ #tiny[长推理链下逐词元价值拟合难度高，且额外消耗 $16 P$ 显存]],
    bg: warn.lighten(93%), c: warn)

  // 右半幅：GRPO 组内 G 采样相对优势归一化
  rect((7.00, 0.10), (13.95, 6.50), radius: 0.12, fill: accent.lighten(95%), stroke: 0.8pt + accent)
  content((10.47, 6.20), anchor: "center",
    small(text(fill: accent)[*GRPO 组内采样相对优势（彻底省去评论家）*]))

  unit(draw, (7.22, 4.02), (8.82, 5.78),
    [*同一问题* \ $q$ \ #tiny[旧策略并行\ 采样 $G$ 条]], bg: white)

  let ys = (5.46, 4.90, 4.34)
  let tags = (
    ([候选 $o_1$（验算正确）], [$r_1 = +1.0$], true),
    ([候选 $o_2$（中途跳步）], [$r_2 = 0.0$], false),
    ([候选 $o_G$（推理正确）], [$r_G = +1.0$], true),
  )
  for idx in range(3) {
    let y = ys.at(idx)
    let item = tags.at(idx)
    unit(draw, (9.22, y - 0.22), (11.72, y + 0.22), tiny[#item.at(0)], new: item.at(2))
    unit(draw, (12.05, y - 0.22), (13.72, y + 0.22), tiny[*#item.at(1)*],
      bg: if item.at(2) { accent.lighten(88%) } else { white })
    line((8.82, 4.90), (9.22, y), stroke: 0.7pt + ink, mark: arrow(ink))
    line((11.72, y), (12.05, y), stroke: 0.7pt + ink, mark: arrow(ink))
  }

  // 加高至 2.02 cm 留足上下边距容纳标题、分式与两行说明
  unit(draw, (7.22, 1.72), (13.72, 3.74),
    [*组内奖励均值与标准差归一化充当优势* \
      #small[$hat(A)_(i, t) = (r_i - mu_r) / (sigma_r + epsilon.alt)$] \
      #tiny[优胜轨迹得正优势抬升概率，劣败轨迹得负优势压低概率 \ 全对或全错零方差组优势归零，无需拟合状态价值网络]],
    new: true, w: 0.9pt)

  line((12.88, 4.10), (12.88, 3.74), stroke: 0.85pt + accent, mark: arrow(accent))

  unit(draw, (7.22, 0.28), (13.72, 1.38),
    [*比率截断结合参考策略散度正则更新演员* $pi_theta$ \
      #tiny[完全免除评论家 $V_psi$，配合规则验证器减半静态显存至 $18 P$]],
    bg: white, c: accent)

  line((10.47, 1.72), (10.47, 1.38), stroke: 0.85pt + accent, mark: arrow(accent))
})
