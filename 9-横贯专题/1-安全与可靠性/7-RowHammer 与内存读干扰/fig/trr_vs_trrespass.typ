// 芯片内黑盒定长表 TRR 机制与 TRRespass 多行诱饵挤出绕过对照
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 4.00), (17.6, 7.75), radius: 0.14, fill: slate_bg, stroke: 0.75pt + green)
  content((8.8, 7.35), anchor: "center", text(fill: green)[传统双侧敲击：黑盒 16 槽位 TRR 有效拦截])

  boxnode(draw, (0.4, 4.40), (5.0, 6.85),
    small(text(fill: blue)[2 行输入流\ $A_1, A_2$ 交替激活\ 未超 16 槽位]),
    bg: blue_bg, c: blue)
  line((5.0, 5.62), (5.8, 5.62), stroke: 0.9pt + green, mark: arrow(green))

  boxnode(draw, (5.8, 4.40), (11.6, 6.85),
    small(text(fill: green)[16 项追踪表\ 槽 1：$A_1$（80）\ 槽 2：$A_2$（80）]),
    bg: green_bg, c: green)
  line((11.6, 5.62), (12.4, 5.62), stroke: 0.9pt + green, mark: arrow(green))

  boxnode(draw, (12.4, 4.40), (17.2, 6.85),
    small(text(fill: green)[`REF` 间隙补刷\ 准确刷新 $A_1/A_2$ 邻行\ 受害行安全]),
    bg: green_bg, c: green)

  rect((0, 0), (17.6, 3.60), radius: 0.14, fill: slate_bg, stroke: 0.75pt + redc)
  content((8.8, 3.20), anchor: "center", text(fill: redc)[TRRespass 多行绕过：18 条诱饵挤出 16 槽位表])

  boxnode(draw, (0.4, 0.35), (5.0, 2.80),
    small(text(fill: redc)[20 行轮番输入\ 2 条真实攻击行\ + 18 条诱饵 $D_1 dots D_18$]),
    bg: red_bg, c: redc)
  line((5.0, 1.57), (5.8, 1.57), stroke: 0.9pt + redc, mark: arrow(redc))

  boxnode(draw, (5.8, 0.35), (11.6, 2.80),
    small(text(fill: orange)[黑盒表遭挤出清零\ 槽 1..16 全被诱饵占满\ $A_1, A_2$ 计数归零]),
    bg: orange_bg, c: orange)
  line((11.6, 1.57), (12.4, 1.57), stroke: 0.9pt + redc, mark: arrow(redc))

  boxnode(draw, (12.4, 0.35), (17.2, 2.80),
    small(text(fill: redc)[`REF` 错刷诱饵邻行\ 受害行漏刷超 $N_"RH"$\ 发生位翻转]),
    bg: red_bg, c: redc)
})
