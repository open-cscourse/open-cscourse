// 图 2：不等长分组矩阵乘（Grouped GEMM）的统一虚拟分块网格映射。
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  // 上层：3 个行数悬殊的异构子矩阵乘
  content((8.6, 7.15), anchor: "center", text(weight: "bold", fill: blue_s)[异构专家子问题（词元行数 $M_g$ 动态不等）])

  card(draw, (0.4, 4.45), (5.3, 6.45),
    [专家 $0$（热门）\
     $M_0 = 19, N_0 = 16$\
     切分为 $2 times 1$ 输出块],
    bg: blue_f, stroke_c: blue_s)

  card(draw, (6.0, 4.45), (11.2, 6.45),
    [专家 $1$（冷门）\
     $M_1 = 7, N_1 = 20$\
     切分为 $1 times 2$ 输出块],
    bg: orange_f, stroke_c: orange_s)

  card(draw, (11.9, 4.45), (16.8, 6.45),
    [专家 $2$（热门）\
     $M_2 = 33, N_2 = 12$\
     切分为 $3 times 1$ 输出块],
    bg: green_f, stroke_c: green_s)

  // 汇聚箭头
  line((2.85, 4.45), (4.2, 3.30), stroke: 0.9pt + blue_s, mark: arrow(blue_s))
  line((8.60, 4.45), (8.6, 3.30), stroke: 0.9pt + orange_s, mark: arrow(orange_s))
  line((14.35, 4.45), (13.0, 3.30), stroke: 0.9pt + green_s, mark: arrow(green_s))
  content((8.6, 3.85), anchor: "center", small[前缀和二分反查组号与块内坐标])

  // 下层：单次启动的一维统一虚拟分块网格 (共 7 个虚拟块)
  rect((0.2, 0.2), (17.0, 3.20), radius: 0.16, fill: gray_f, stroke: 0.85pt + gray_s)
  content((8.6, 2.75), anchor: "center", text(weight: "bold")[单次启动的一维统一虚拟分块网格（免零填充与多轮启动气泡）])

  let tiles = (
    (0.55, 2.65, [块 $0$\ $(0,0,0)$], blue_f, blue_s),
    (2.85, 4.95, [块 $1$\ $(0,1,0)$], blue_f, blue_s),
    (5.15, 7.25, [块 $2$\ $(1,0,0)$], orange_f, orange_s),
    (7.45, 9.55, [块 $3$\ $(1,0,1)$], orange_f, orange_s),
    (9.75, 11.85, [块 $4$\ $(2,0,0)$], green_f, green_s),
    (12.05, 14.15, [块 $5$\ $(2,1,0)$], green_f, green_s),
    (14.35, 16.45, [块 $6$\ $(2,2,0)$], green_f, green_s),
  )
  for (x0, x1, lbl, bgc, stc) in tiles {
    card(draw, (x0, 0.55), (x1, 2.25), small(lbl), bg: bgc, stroke_c: stc)
  }
})
