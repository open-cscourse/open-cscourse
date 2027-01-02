// 不可信云存储服务器绕过静态数字签名的回滚与分叉视图攻击
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：回滚重放攻击
  rect((0, 0), (8.5, 8.0), radius: 0.14, fill: slate_bg, stroke: 0.75pt + redc)
  content((4.25, 7.55), anchor: "center", text(fill: redc)[攻击一：单用户回滚重放])

  boxnode(draw, (0.55, 5.65), (7.95, 6.95),
    small([用户曾合法签发\ $"Sig"_U(R_"old")$ 与 $"Sig"_U(R_"new")$]),
    bg: blue_bg, c: blue)

  line((4.25, 5.65), (4.25, 4.85), stroke: 0.85pt + redc, mark: arrow(redc))

  boxnode(draw, (0.55, 3.45), (7.95, 4.85),
    small(text(fill: redc)[服务器隐瞒 $R_"new"$\ 原样重放旧根 $"Sig"_U(R_"old")$]),
    bg: red_bg, c: redc)

  line((4.25, 3.45), (4.25, 2.65), stroke: 0.85pt + orange, mark: arrow(orange))

  boxnode(draw, (0.55, 0.55), (7.95, 2.65),
    small(text(fill: orange)[静态验签与证明均合法\ 客户端误载旧漏洞版本\ 新写入遭静默抹除]),
    bg: orange_bg, c: orange)

  // 右栏：多用户分叉视图攻击
  rect((9.1, 0), (17.6, 8.0), radius: 0.14, fill: slate_bg, stroke: 0.75pt + redc)
  content((13.35, 7.55), anchor: "center", text(fill: redc)[攻击二：多用户分叉欺骗])

  boxnode(draw, (10.7, 5.8), (16.0, 6.95),
    small([共同基线 $R_0$\ 甲乙视图一致]),
    bg: blue_bg, c: blue)

  line((12.2, 5.8), (11.1, 4.85), stroke: 0.85pt + redc, mark: arrow(redc))
  line((14.5, 5.8), (15.6, 4.85), stroke: 0.85pt + redc, mark: arrow(redc))

  boxnode(draw, (9.45, 3.15), (13.1, 4.85),
    small(text(fill: orange)[分支 A（甲）\ 含甲更新\ 隐瞒乙提交]),
    bg: orange_bg, c: orange)

  boxnode(draw, (13.6, 3.15), (17.25, 4.85),
    small(text(fill: orange)[分支 B（乙）\ 含乙补丁\ 隐瞒甲提交]),
    bg: orange_bg, c: orange)

  line((11.25, 3.15), (12.4, 2.25), stroke: 0.8pt + redc, mark: arrow(redc))
  line((15.45, 3.15), (14.3, 2.25), stroke: 0.8pt + redc, mark: arrow(redc))

  boxnode(draw, (9.45, 0.55), (17.25, 2.25),
    small(text(fill: redc)[两条平行历史各自验签自洽\ 甲乙遭长期隔离却无察觉]),
    bg: red_bg, c: redc)
})
