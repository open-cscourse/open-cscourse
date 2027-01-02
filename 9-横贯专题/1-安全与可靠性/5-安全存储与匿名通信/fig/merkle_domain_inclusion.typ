// 默克尔哈希树域分离与 O(log N) 单块包含性证明
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (17.6, 8.8), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((8.8, 8.35), anchor: "center", [默克尔哈希树域分离构造与块 $B_2$ 包含性证明])

  // 树根
  boxnode(draw, (6.2, 6.7), (11.4, 7.85),
    small(text(fill: green)[本地可信树根 $R_4$（32 B）\ $H("0x01" || h_(01) || h_(23))$]),
    bg: green_bg, c: green, w: 1.0pt)

  // 中间层
  boxnode(draw, (2.2, 4.65), (7.2, 5.8),
    small(text(fill: orange)[左兄弟哈希 $h_(01)$\ 服务器随包附带]),
    bg: orange_bg, c: orange)
  boxnode(draw, (10.4, 4.65), (15.4, 5.8),
    small(text(fill: blue)[本地重算 $h_(23)$\ $H("0x01" || h_2 || h_3)$]),
    bg: blue_bg, c: blue)

  line((4.7, 5.8), (7.6, 6.7), stroke: 0.85pt + orange, mark: arrow(orange))
  line((12.9, 5.8), (10.0, 6.7), stroke: 0.85pt + blue, mark: arrow(blue))

  // 叶节点层
  boxnode(draw, (0.5, 2.5), (4.1, 3.65),
    small([$h_0 = H("0x00" || B_0)$\ 叶数据块 $B_0$]),
    bg: white, c: slate)
  boxnode(draw, (4.7, 2.5), (8.3, 3.65),
    small([$h_1 = H("0x00" || B_1)$\ 叶数据块 $B_1$]),
    bg: white, c: slate)
  boxnode(draw, (9.1, 2.5), (12.9, 3.65),
    small(text(fill: blue)[$h_2 = H("0x00" || B_2)$\ 待验目标块 $B_2$]),
    bg: blue_bg, c: blue, w: 1.0pt)
  boxnode(draw, (13.5, 2.5), (17.1, 3.65),
    small(text(fill: orange)[右兄弟哈希 $h_3$\ 服务器随包附带]),
    bg: orange_bg, c: orange)

  line((2.3, 3.65), (4.1, 4.65), stroke: 0.75pt + slate)
  line((6.5, 3.65), (5.3, 4.65), stroke: 0.75pt + slate)
  line((11.0, 3.65), (12.3, 4.65), stroke: 0.85pt + blue, mark: arrow(blue))
  line((15.3, 3.65), (13.5, 4.65), stroke: 0.85pt + orange, mark: arrow(orange))

  // 底部说明栏
  boxnode(draw, (0.5, 0.35), (8.5, 1.9),
    small(text(fill: green)[验证路径仅需 $ceil(log_2 N)$ 枚兄弟哈希\ 4 TiB 云盘单块证明仅 960 B]),
    bg: green_bg, c: green)
  boxnode(draw, (9.1, 0.35), (17.1, 1.9),
    small(text(fill: redc)[域分离阻断跨层伪装攻击\ 拼接 $h_0 || h_1$ 无法冒充叶块]),
    bg: red_bg, c: redc)
})
