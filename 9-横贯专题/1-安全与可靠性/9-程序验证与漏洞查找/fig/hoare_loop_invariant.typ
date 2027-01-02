// 霍尔三元组与循环不变式四项归纳验证义务
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (17.6, 8.2), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((8.8, 7.75), anchor: "center", text(fill: ink)[霍尔三元组 ${P}\; "while"\; B\; "do"\; S\; {Q}$ 与循环不变式归纳拆解])

  // 顶部循环控制流示意
  boxnode(draw, (0.4, 5.1), (4.2, 6.8),
    small(text(fill: blue)[前置条件 $P$\ 合法初始状态]),
    bg: blue_bg, c: blue)
  line((4.2, 5.95), (5.2, 5.95), stroke: 0.85pt + blue, mark: arrow(blue))

  boxnode(draw, (5.2, 5.1), (12.4, 6.8),
    small(text(fill: orange)[循环不变式 $I$ 与非负秩函数 $V$\ 若守卫 $B$ 成立，则执行循环体 $S$]),
    bg: orange_bg, c: orange)

  // 循环回边
  line((10.5, 5.1), (10.5, 4.35), (7.1, 4.35), (7.1, 5.1), stroke: 0.85pt + orange, mark: arrow(orange))
  content((8.8, 4.62), anchor: "center", tiny(text(fill: orange)[$B$ 为真：保持 $I$ 且 $V$ 严格递减]))

  line((12.4, 5.95), (13.4, 5.95), stroke: 0.85pt + green, mark: arrow(green))
  content((12.9, 6.32), anchor: "center", tiny(text(fill: green)[$not B$]))

  boxnode(draw, (13.4, 5.1), (17.2, 6.8),
    small(text(fill: green)[后置条件 $Q$\ 退出后必满足]),
    bg: green_bg, c: green)

  // 底部四条有限验证义务
  boxnode(draw, (0.4, 0.45), (4.35, 3.6),
    small(text(fill: blue)[1. 初态建立\ $P => I$\ 入环前不变式成立]),
    bg: white, c: blue)

  boxnode(draw, (4.7, 0.45), (8.65, 3.6),
    small(text(fill: orange)[2. 归纳保持\ $(I and B) => "wp"(S, I)$\ 单步后不变式仍成立]),
    bg: white, c: orange)

  boxnode(draw, (9.0, 0.45), (12.95, 3.6),
    small(text(fill: green)[3. 退出蕴含\ $(I and not B) => Q$\ 退出瞬间推出目标]),
    bg: white, c: green)

  boxnode(draw, (13.3, 0.45), (17.2, 3.6),
    small(text(fill: redc)[4. 有限终止\ $V >= 0$ 且 $V_"next" < V$\ 良基集排除死循环]),
    bg: red_bg, c: redc)
})
