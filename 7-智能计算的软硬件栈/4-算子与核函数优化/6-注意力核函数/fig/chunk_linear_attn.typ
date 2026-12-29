#import "common.typ": *
#show: page-setup

#canvas(length: 0.78cm, {
  import draw: *

  content((8.2, 6.25), title-txt[分块并行线性注意力（跨宏块状态递推与块内张量核心并行）])
  rect((0.0, 0.0), (16.4, 5.85), radius: 0.15, fill: gray-f, stroke: 0.8pt + gray-s)

  // 左侧输入状态
  rbox(draw, (0.45, 3.65), (4.15, 5.35), [上一宏块紧凑状态\ $H_([c-1]) in RR^(d times d)$], fill: orange-f, stroke: orange-s)
  rbox(draw, (0.45, 0.65), (4.15, 2.45), [当前宏块输入切片\ $Q_([c]), K_([c]), V_([c])$\ #small[宏块长度 $C times d$]], fill: blue-f, stroke: blue-s)

  // 状态传递顶路
  line((4.15, 4.75), (5.35, 4.75), stroke: 0.9pt + orange-s, mark: arr(orange-s))
  rbox(draw, (5.35, 4.10), (11.25, 5.40), [状态更新 $H_([c]) = gamma H_([c-1]) + K_([c])^top V_([c])$], fill: orange-f, stroke: orange-s)
  line((11.25, 4.75), (12.35, 4.75), stroke: 0.9pt + orange-s, mark: arr(orange-s))
  rbox(draw, (12.35, 4.10), (15.95, 5.40), [传向宏块 $c+1$\ #small[状态 $H_([c])$]], fill: orange-f, stroke: orange-s)

  // 块内两条张量核心并行通路
  line((4.15, 4.10), (5.35, 3.05), stroke: 0.85pt + green-s, mark: arr(green-s))
  line((4.15, 1.95), (5.35, 2.85), stroke: 0.85pt + blue-s, mark: arr(blue-s))
  rbox(draw, (5.35, 2.25), (11.25, 3.65), [跨块历史贡献 $Q_([c]) H_([c-1])$\ #small[张量核心矩阵乘并行计算]], fill: green-f, stroke: green-s)

  line((4.15, 1.20), (5.35, 1.20), stroke: 0.85pt + blue-s, mark: arr(blue-s))
  rbox(draw, (5.35, 0.45), (11.25, 1.85), [块内局部因果 $((Q_([c]) K_([c])^top) dot.o M) V_([c])$\ #small[$C times C$ 局部矩阵完全驻留片上 SRAM]], fill: green-f, stroke: green-s)

  // 右侧汇总输出
  line((11.25, 2.95), (12.35, 2.25), stroke: 0.9pt + green-s, mark: arr(green-s))
  line((11.25, 1.15), (12.35, 1.75), stroke: 0.9pt + green-s, mark: arr(green-s))
  rbox(draw, (12.35, 0.65), (15.95, 3.35), [相加得宏块输出\ $O_([c]) in RR^(C times d)$\ #small[总复杂度\ $O(N C d + N d^2)$]], fill: blue-f, stroke: green-s)
})
