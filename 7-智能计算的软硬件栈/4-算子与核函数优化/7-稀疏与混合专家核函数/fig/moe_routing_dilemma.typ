// 混合专家动态 Top-K 路由偏斜与静态容量两难对照图
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  // 左侧 动态偏斜路由计数
  card(
    draw,
    (0.0, 0.4),
    (5.5, 5.4),
    text(fill: blue_s)[动态 Top-2 路由计数\ \ 专家 0 分到 15 词元\ 专家 1 分到 12 词元\ 专家 2 分到 0 词元\ 专家 3 分到 11 词元],
    bg: blue_f,
    c: blue_s,
  )

  // 右上 静态小容量裁剪丢弃
  card(
    draw,
    (6.5, 3.1),
    (17.4, 5.4),
    text(fill: org_s)[静态小容量裁剪（设上限 C = 12，拼为 `[4, 12, H]`）\ 专家 0 超出的 3 个词元被直接截断丢弃，损伤模型精度\ 空专家 2 仍被迫填充并空算 12 行全零向量],
    bg: org_f,
    c: org_s,
  )

  // 右下 静态最大包络填充浪费
  card(
    draw,
    (6.5, 0.4),
    (17.4, 2.7),
    text(fill: gry_s)[静态最大包络补零（设上限 C = 16，拼为 `[4, 16, H]`）\ 虽避免词元丢弃，但统一分配 64 行，含 26 行全零填充\ 逾四成张量核心乘加与显存带宽消耗在无效零行上],
    bg: gry_f,
    c: gry_s,
  )

  line((5.5, 3.8), (6.46, 4.25), stroke: 0.85pt + org_s, mark: arr(org_s))
  line((5.5, 2.0), (6.46, 1.55), stroke: 0.85pt + gry_s, mark: arr(gry_s))
})
