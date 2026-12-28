// 6.1.6 去噪扩散模型前向闭式加噪、反向迭代去噪与流匹配直线传输轨迹对比图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 总宽 14.20 cm

  // 上半：扩散前向与反向马尔可夫链 (y: 3.30 .. 6.42)
  rect((0, 3.30), (14.20, 6.42), radius: 0.12, fill: grey.lighten(60%), stroke: 0.75pt + ink.lighten(40%))
  content((7.10, 6.12), anchor: "center", [*去噪扩散概率模型（DDPM / DDIM）前向加噪与反向去噪机制*])

  let nodes = (
    (0.38, [*干净样本 $x_0$*], [$x_0 ~ p_("data")(x)$ \ 潜空间或像素流形], ok_col),
    (3.98, [*中间态 $x_(t-1)$*], [含部分结构与噪声 \ 反向单步目标分布], accent),
    (7.58, [*加噪态 $x_t$*], [网络 $epsilon_theta (x_t, t, c)$ \ 预测噪声或分数], accent),
    (11.22, [*纯噪声 $x_T$*], [$x_T ~ cal(N)(0, I)$ \ 各向同性标准高斯], warn),
  )

  for (x, title, desc, col) in nodes {
    rect((x, 3.75), (x + 2.58, 5.05), radius: 0.10, fill: col.lighten(94%), stroke: 0.85pt + col)
    content((x + 1.29, 4.72), anchor: "center", text(fill: col)[#title])
    content((x + 1.29, 4.18), anchor: "center", align(center, tiny[#desc]))
  }

  // 上方闭式一步前向加噪弧线
  bezier((1.67, 5.05), (8.87, 5.05), (3.60, 5.58), (6.95, 5.58), stroke: 0.9pt + ink, mark: arrow(ink))
  content((5.27, 5.72), anchor: "center", tiny[*前向任意步闭式加噪* $q(x_t | x_0) = cal(N)(sqrt(overline(alpha)_t) x_0, (1 - overline(alpha)_t) I)$])

  line((10.16, 4.62), (11.22, 4.62), stroke: 0.8pt + ink, mark: arrow(ink))
  content((10.69, 4.86), anchor: "center", tiny[继续加噪])

  // 下方反向去噪箭头
  line((11.22, 4.18), (10.16, 4.18), stroke: 0.85pt + warn, mark: arrow(warn))
  content((10.69, 3.52), anchor: "center", tiny(text(fill: warn)[反向采样起点]))

  line((7.58, 4.18), (6.56, 4.18), stroke: 0.9pt + accent, mark: arrow(accent))
  content((7.07, 3.52), anchor: "center", tiny(text(fill: accent)[反向去噪 $p_theta (x_(t-1) | x_t)$]))

  line((3.98, 4.18), (2.96, 4.18), stroke: 0.9pt + ok_col, mark: arrow(ok_col))
  content((3.47, 3.52), anchor: "center", tiny(text(fill: ok_col)[恢复干净样本]))

  // 下半左：弯曲随机扩散轨迹 vs 直线流匹配轨迹 (0 .. 8.35, y: 0.12 .. 3.05)
  rect((0, 0.12), (8.35, 3.05), radius: 0.12, fill: white, stroke: 0.75pt + ink.lighten(40%))
  content((4.17, 2.75), anchor: "center", [*扩散弯曲轨迹与流匹配直线向量场对比*])

  unit(draw, (0.28, 0.48), (1.88, 2.32),
    align(center)[*先验噪声*\ #tiny[$z_0 ~ cal(N)(0, I)$ \ $t = 0$]],
    bg: warn.lighten(94%), c: warn)

  unit(draw, (6.47, 0.48), (8.07, 2.32),
    align(center)[*目标数据*\ #tiny[$x_1 ~ p_("data")$ \ $t = 1$]],
    bg: ok_col.lighten(94%), c: ok_col)

  // 弯曲扩散轨迹（虚线）
  bezier((1.88, 1.85), (6.47, 1.85), (3.15, 2.48), (5.20, 1.28),
    stroke: (paint: warn, thickness: 1.0pt, dash: "dashed"), mark: arrow(warn))
  content((4.17, 2.25), anchor: "center", tiny(text(fill: warn)[扩散轨迹曲率大，需多步离散求解]))

  // 直线流匹配轨迹（实线）
  line((1.88, 1.05), (6.47, 1.20), stroke: 1.25pt + accent, mark: arrow(accent))
  content((4.17, 0.62), anchor: "center", align(center, tiny(text(fill: accent)[*直线流匹配* $x_t = (1-t) z_0 + t x_1$\ 直接拟合恒定速度 $x_1 - z_0$])))

  // 下半右：潜空间扩散与无分类器引导 CFG (8.62 .. 14.20, y: 0.12 .. 3.05)
  rect((8.62, 0.12), (14.20, 3.05), radius: 0.12, fill: accent.lighten(95%), stroke: 0.75pt + accent)
  content((11.41, 2.75), anchor: "center", text(fill: accent)[*潜空间压缩与无分类器引导*])

  unit(draw, (8.88, 1.60), (13.94, 2.45),
    align(center)[#tiny[*潜空间扩散（LDM）*\ 自编码器将像素压缩至紧凑潜空间降算力]],
    bg: white, c: accent, w: 0.75pt)

  unit(draw, (8.88, 0.30), (13.94, 1.42),
    align(center)[#tiny[*无分类器引导（CFG）* 外推条件方向\ $hat(epsilon) = epsilon_theta (x_t, nothing) + w (epsilon_theta (x_t, c) - epsilon_theta (x_t, nothing))$]],
    bg: white, c: accent, w: 0.75pt)
})
