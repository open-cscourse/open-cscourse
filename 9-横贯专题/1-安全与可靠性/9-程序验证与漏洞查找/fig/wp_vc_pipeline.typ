// 最弱前置条件（WP）反向重写规则与 8 位中点溢出验证条件对照
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 3.8), (17.6, 8.0), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((8.8, 7.55), anchor: "center", text(fill: ink)[最弱前置条件（WP）自后向前符号替换生成验证条件])

  boxnode(draw, (0.4, 4.3), (5.7, 6.9),
    small(text(fill: blue)[赋值公理\ $"wp"(x := E, Q) = Q[E / x]$\ 用右侧表达式替换 $x$]),
    bg: blue_bg, c: blue)
  line((5.7, 5.6), (6.15, 5.6), stroke: 0.85pt + slate, mark: arrow(slate))

  boxnode(draw, (6.15, 4.3), (11.45, 6.9),
    small(text(fill: orange)[顺序复合\ $"wp"(C_1; C_2, Q)$\ $= "wp"(C_1, "wp"(C_2, Q))$]),
    bg: orange_bg, c: orange)
  line((11.45, 5.6), (11.9, 5.6), stroke: 0.85pt + slate, mark: arrow(slate))

  boxnode(draw, (11.9, 4.3), (17.2, 6.9),
    small(text(fill: green)[条件分支\ $(B => "wp"(C_1, Q))$\ $and (not B => "wp"(C_2, Q))$]),
    bg: green_bg, c: green)

  rect((0, 0.0), (17.6, 3.45), radius: 0.14, fill: slate_bg, stroke: 0.75pt + accent)
  content((8.8, 3.0), anchor: "center", text(fill: accent)[8 位无符号二分中点验证条件：$P equiv (0 <= "low" <= "high" < 256) => ("low" <= "mid" <= "high")$])

  boxnode(draw, (0.4, 0.4), (8.5, 2.45),
    small(text(fill: redc)[直接相加 `((low + high) & 0xFF) >> 1`\ 反例 `low=1, high=255` 模回绕得 `mid=0`]),
    bg: red_bg, c: redc)

  boxnode(draw, (9.1, 0.4), (17.2, 2.45),
    small(text(fill: green)[差值右移 `low + ((high - low) >> 1)`\ 差值不越位宽上限，全定义域无反例得证]),
    bg: green_bg, c: green)
})
