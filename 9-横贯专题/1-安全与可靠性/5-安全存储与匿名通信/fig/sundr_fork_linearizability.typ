// SUNDR 版本向量交叉签名与分叉一致性反制机理
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (17.6, 8.4), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((8.8, 7.98), anchor: "center", [SUNDR 版本向量交叉签名与分叉锁定])

  // 基线状态
  boxnode(draw, (5.5, 6.4), (12.1, 7.5),
    small(text(fill: blue)[基线向量 $V_0 = ["甲" 1, "乙" 1]$\ 签名构成严格全序链]),
    bg: blue_bg, c: blue)

  line((7.3, 6.4), (4.6, 5.4), stroke: 0.9pt + orange, mark: arrow(orange))
  line((10.3, 6.4), (13.0, 5.4), stroke: 0.9pt + orange, mark: arrow(orange))

  // 分叉两侧
  boxnode(draw, (0.6, 4.0), (8.2, 5.4),
    small(text(fill: orange)[甲递增自身槽位\ 签发 $V_"甲" = ["甲" 2, "乙" 1]$]),
    bg: orange_bg, c: orange)

  boxnode(draw, (9.4, 4.0), (17.0, 5.4),
    small(text(fill: orange)[服务器隐瞒甲更新\ 乙签出 $V_"乙" = ["甲" 1, "乙" 2]$]),
    bg: orange_bg, c: orange)

  // 偏序不可比冲突箭头
  line((4.4, 4.0), (6.5, 3.15), stroke: 0.9pt + redc, mark: arrow(redc))
  line((13.2, 4.0), (11.1, 3.15), stroke: 0.9pt + redc, mark: arrow(redc))

  boxnode(draw, (1.6, 1.9), (16.0, 3.15),
    small(text(fill: redc)[偏序不可比：$V_"甲" lt.eq.not V_"乙"$ 且 $V_"乙" lt.eq.not V_"甲"$\ 永无法再合并分支，带外互换 32 B 摘要必暴露]),
    bg: red_bg, c: redc, w: 1.0pt)

  // 消除分叉的两种强锚点
  boxnode(draw, (0.6, 0.35), (8.4, 1.5),
    small(text(fill: green)[硬件单调计数器（TEE）\ 物理阻止同序号双签]),
    bg: green_bg, c: green)

  boxnode(draw, (9.2, 0.35), (17.0, 1.5),
    small(text(fill: green)[$3f+1$ 拜占庭见证节点\ $2f+1$ 联署交集消除分叉]),
    bg: green_bg, c: green)
})
