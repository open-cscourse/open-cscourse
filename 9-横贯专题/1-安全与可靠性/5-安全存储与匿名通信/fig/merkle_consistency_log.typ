// 只读追加透明日志的前缀一致性证明机理
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (17.6, 8.2), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((8.8, 7.75), anchor: "center", [只读追加透明日志由 $m = 4$ 增至 $n = 6$ 的一致性证明])

  // 新树根
  boxnode(draw, (5.8, 6.1), (11.8, 7.25),
    small(text(fill: blue)[新签名树头 $(6, R_6)$\ 核验 $H("0x01" || R_4 || h_(45)) = R_6$]),
    bg: blue_bg, c: blue, w: 1.0pt)

  // 左右子树
  boxnode(draw, (1.2, 3.85), (7.6, 5.15),
    small(text(fill: green)[审计员本地旧根 $(4, R_4)$\ 锚定前 4 条完整历史前缀]),
    bg: green_bg, c: green, w: 1.0pt)

  boxnode(draw, (10.0, 3.85), (16.4, 5.15),
    small(text(fill: orange)[证明附带增量子树根 $h_(45)$\ 无需下载全部历史条目]),
    bg: orange_bg, c: orange, w: 0.9pt)

  line((4.4, 5.15), (7.8, 6.1), stroke: 0.9pt + green, mark: arrow(green))
  line((13.2, 5.15), (9.8, 6.1), stroke: 0.9pt + orange, mark: arrow(orange))

  // 底层记录条带
  boxnode(draw, (0.6, 1.85), (8.2, 3.05),
    small([已封存历史记录 $B_0, B_1, B_2, B_3$\ 原封未动构成新树前 4 项前缀]),
    bg: white, c: green)

  boxnode(draw, (9.4, 1.85), (17.0, 3.05),
    small([新追加记录 $B_4, B_5$\ 计算 $h_(45) = H("0x01" || h_4 || h_5)$]),
    bg: white, c: orange)

  line((4.4, 3.05), (4.4, 3.85), stroke: 0.75pt + green)
  line((13.2, 3.05), (13.2, 3.85), stroke: 0.75pt + orange)

  // 底部反制结论
  boxnode(draw, (0.6, 0.35), (17.0, 1.35),
    small(text(fill: redc)[若日志服务器暗中删改旧条目 $B_1$，重算旧根与本地 $R_4$ 立即失配并当场拒收]),
    bg: red_bg, c: redc)
})
