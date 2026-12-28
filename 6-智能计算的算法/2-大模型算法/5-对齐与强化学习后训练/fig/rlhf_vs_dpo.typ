// 6.2.5 RLHF 四模型在线 PPO 循环与直接偏好优化 DPO 架构对照图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 13.95

  // 顶部面板：RLHF + PPO 四模型在线循环
  rect((0, 3.02), (W, 6.82), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((W / 2, 6.54), anchor: "center",
    small[*路线甲  经典人类反馈强化学习在线循环（四套模型常驻显存，静态状态约 $36 P$ 字节）*])

  unit(draw, (0.22, 4.35), (1.72, 5.55),
    [*提示集* \ #tiny[输入问题 $x$]], bg: white)

  unit(draw, (2.15, 4.30), (4.55, 5.60),
    [*演员策略* $pi_theta$ \ #tiny[可训练（$16 P$）\ 在线采样回答 $y$]], new: true, w: 0.9pt)

  line((1.72, 4.95), (2.15, 4.95), stroke: 0.8pt + ink, mark: arrow(ink))

  unit(draw, (5.15, 5.24), (8.60, 6.12),
    [*奖励模型* $r_phi (x, y)$ \ #tiny[冻结（$2 P$）输出偏好分]], bg: white)

  unit(draw, (5.15, 4.22), (8.60, 5.10),
    [*参考策略* $pi_"ref" (y | x)$ \ #tiny[冻结（$2 P$）算散度惩罚]], bg: white)

  unit(draw, (5.15, 3.20), (8.60, 4.08),
    [*价值评论家* $V_psi (s_t)$ \ #tiny[可训练（$16 P$）估状态值]], bg: warn.lighten(92%), c: warn)

  line((4.55, 5.25), (5.15, 5.68), stroke: 0.8pt + ink, mark: arrow(ink))
  line((4.55, 4.95), (5.15, 4.66), stroke: 0.8pt + ink, mark: arrow(ink))
  line((4.55, 4.65), (5.15, 3.64), stroke: 0.8pt + warn, mark: arrow(warn))

  // 去掉 #v(2pt) 并加高框体至 2.40 cm 容纳 5 行
  unit(draw, (9.20, 3.55), (13.72, 5.98),
    [*优势估计与 PPO 截断* \
      #tiny[总奖励 $r_phi - beta ln(pi_theta / pi_"ref")$ \
        逆序递推广义优势估计 $hat(A)_t$ \
        截断比率 $r_t (theta)$ 防策略剧变 \
        同步反传更新 $pi_theta$ 与 $V_psi$]],
    new: true, w: 0.9pt)

  line((8.60, 5.68), (9.20, 5.35), stroke: 0.8pt + ink, mark: arrow(ink))
  line((8.60, 4.66), (9.20, 4.76), stroke: 0.8pt + ink, mark: arrow(ink))
  line((8.60, 3.64), (9.20, 4.18), stroke: 0.8pt + warn, mark: arrow(warn))
  line((11.46, 5.98), (11.46, 6.26), (3.35, 6.26), (3.35, 5.60),
    stroke: (paint: accent, thickness: 0.8pt, dash: "dashed"), mark: arrow(accent))

  // 底部面板：直接偏好优化 DPO
  rect((0, 0.10), (W, 2.78), radius: 0.12, fill: accent.lighten(95%), stroke: 0.8pt + accent)
  content((W / 2, 2.50), anchor: "center",
    small(text(fill: accent)[*路线乙  直接偏好优化 DPO（闭式反解免除奖励模型与评论家，静态状态约 $18 P$ 字节）*]))

  unit(draw, (0.22, 0.45), (2.92, 2.05),
    [*成对偏好数据* \ #tiny[同一提示 $x$ 下对比 \ 优选 $y_w$ 与劣选 $y_l$]], bg: white)

  unit(draw, (3.42, 1.32), (6.72, 2.18),
    [*当前策略* $pi_theta (y | x)$ \ #tiny[可训练（$16 P$）求序列概率]], new: true)

  unit(draw, (3.42, 0.30), (6.72, 1.16),
    [*参考策略* $pi_"ref" (y | x)$ \ #tiny[冻结（$2 P$）提供基准概率]], bg: white)

  line((2.92, 1.52), (3.42, 1.75), stroke: 0.8pt + ink, mark: arrow(ink))
  line((2.92, 0.98), (3.42, 0.73), stroke: 0.8pt + ink, mark: arrow(ink))

  unit(draw, (7.22, 0.42), (10.52, 2.08),
    [*构造隐式奖励差* \ #tiny[$hat(r)_theta = beta ln(pi_theta / pi_"ref")$ \ 相减消去配分函数 $Z(x)$]], bg: white, c: accent)

  line((6.72, 1.75), (7.22, 1.50), stroke: 0.8pt + accent, mark: arrow(accent))
  line((6.72, 0.73), (7.22, 1.00), stroke: 0.8pt + ink, mark: arrow(ink))

  unit(draw, (11.02, 0.45), (13.72, 2.05),
    [*交叉熵直接反传* \ #tiny[$-ln sigma(hat(r)_w - hat(r)_l)$ \ 错排样本自动放大权重]], new: true, w: 0.9pt)

  line((10.52, 1.25), (11.02, 1.25), stroke: 0.85pt + accent, mark: arrow(accent))
})
