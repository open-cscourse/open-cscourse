// RowPress 字线长开持续漏电与 Half-Double 距离 2 远距接力耦合机理
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 4.00), (17.6, 7.85), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((8.8, 7.45), anchor: "center", text(fill: accent)[RowPress 字线长开：延长导通 $t_"ON"$ 使所需 `ACT` 锐减一至二阶])

  rect((0.4, 4.30), (8.4, 7.05), radius: 0.10, fill: white, stroke: 0.75pt + blue)
  content((4.4, 6.72), anchor: "center", small(text(fill: blue)[传统 RowHammer：短脉冲高频开关]))
  line((0.8, 5.35), (8.0, 5.35), stroke: 0.65pt + slate)
  for i in range(8) {
    let x0 = 1.0 + i * 0.84
    line((x0, 5.35), (x0, 6.20), (x0 + 0.28, 6.20), (x0 + 0.28, 5.35), stroke: 1.1pt + blue)
  }
  content((4.4, 4.82), anchor: "center", tiny(text(fill: ink)[$t_"ON" approx 35$ ns，需万次 `ACT` 累计]))

  rect((9.2, 4.30), (17.2, 7.05), radius: 0.10, fill: white, stroke: 0.75pt + redc)
  content((13.2, 6.72), anchor: "center", small(text(fill: redc)[RowPress：同页连续读拉长 $t_"ON"$]))
  line((9.6, 5.35), (16.8, 5.35), stroke: 0.65pt + slate)
  line((9.9, 5.35), (9.9, 6.20), (12.8, 6.20), (12.8, 5.35), stroke: 1.2pt + redc)
  line((13.5, 5.35), (13.5, 6.20), (16.4, 6.20), (16.4, 5.35), stroke: 1.2pt + redc)
  content((11.35, 5.78), anchor: "center", tiny(text(fill: redc)[$t_"ON" >> t_"RAS"$]))
  content((14.95, 5.78), anchor: "center", tiny(text(fill: redc)[持续漏电]))
  content((13.2, 4.82), anchor: "center", tiny(text(fill: redc)[单次等效逾 10x，数百 `ACT` 绕过计数]))

  rect((0, 0), (17.6, 3.55), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((8.8, 3.15), anchor: "center", text(fill: accent)[Half-Double 距离 2 接力：近邻补刷反充当放大器])

  boxnode(draw, (0.4, 0.40), (5.0, 2.70),
    small(text(fill: redc)[核心攻击行 $R$\ 高频猛烈敲击\ 强场预载 $R+1$]),
    bg: red_bg, c: redc)

  line((5.0, 1.55), (6.3, 1.55), stroke: 1.0pt + redc, mark: arrow(redc))
  content((5.65, 1.95), anchor: "center", tiny(text(fill: redc)[强应力]))

  boxnode(draw, (6.3, 0.40), (11.3, 2.70),
    small(text(fill: orange)[距离 1 中间行 $R+1$\ 防护电路触发\ 数十次补刷激活]),
    bg: orange_bg, c: orange)

  line((11.3, 1.55), (12.6, 1.55), stroke: 1.0pt + orange, mark: arrow(orange))
  content((11.95, 1.95), anchor: "center", tiny(text(fill: orange)[非线性接力]))

  boxnode(draw, (12.6, 0.40), (17.2, 2.70),
    small(text(fill: blue)[距离 2 受害行 $R+2$\ 跨越中间隔离行\ 诱发不可逆翻位]),
    bg: blue_bg, c: blue)
})
