// 图 1：朴素单点内积重复访存与二维外积分块数据重用对比。
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：朴素单点内积 (0 .. 8.0)
  rect((0.0, 0.0), (8.0, 7.6), radius: 0.18, fill: gray_f, stroke: 0.85pt + red_s)
  content((4.0, 7.05), anchor: "center", text(weight: "bold", fill: red_s)[朴素单点内积（无跨点重用）])

  // A 矩阵与单行高亮（高 0.28 < 10pt，纯几何装饰）
  rect((0.55, 4.35), (2.45, 5.95), fill: white, stroke: 0.75pt + gray_s)
  rect((0.55, 5.20), (2.45, 5.46), fill: orange_f, stroke: 0.7pt + red_s)
  content((1.50, 6.32), anchor: "center", small[$A$ ($M times K$)])

  // B 矩阵与单列高亮（宽 0.26 < 14pt，纯几何装饰）
  rect((2.95, 4.35), (4.55, 6.15), fill: white, stroke: 0.75pt + gray_s)
  rect((3.62, 4.35), (3.88, 6.15), fill: orange_f, stroke: 0.7pt + red_s)
  content((3.75, 6.45), anchor: "center", small[$B$ ($K times N$)])

  // C 矩阵与单点
  rect((5.15, 4.35), (7.15, 5.95), fill: white, stroke: 0.75pt + gray_s)
  rect((5.98, 5.20), (6.24, 5.46), fill: red_s, stroke: none)
  content((6.15, 6.32), anchor: "center", small[$C_(i, j)$ 单点])

  card(draw, (0.55, 0.55), (7.45, 3.65),
    [每算 $1$ 个输出点重读 $2 K$ 元素\
     总片外读取高达 $2 M N K$ 元素\
     半精度算术强度仅约 $0.5$ FLOP/B],
    bg: red_f, stroke_c: red_s)

  // 右栏：二维外积分块 (8.6 .. 17.4)
  rect((8.6, 0.0), (17.4, 7.6), radius: 0.18, fill: gray_f, stroke: 0.85pt + blue_s)
  content((13.0, 7.05), anchor: "center", text(weight: "bold", fill: blue_s)[二维外积微块（寄存器高重用）])

  // 列片段 TM x 1
  rect((9.55, 4.20), (9.90, 5.85), fill: blue_f, stroke: 0.8pt + blue_s)
  content((9.10, 5.02), anchor: "center", small[$T_M$])
  content((10.35, 5.02), anchor: "center", [$times$])

  // 行片段 1 x TN
  rect((10.80, 5.98), (12.80, 6.30), fill: orange_f, stroke: 0.8pt + orange_s)
  content((11.80, 6.58), anchor: "center", small[$T_N$])

  // 累加微块 TM x TN
  rect((10.80, 4.20), (12.80, 5.80), fill: green_f, stroke: 0.85pt + green_s)
  for gx in (11.30, 11.80, 12.30) {
    line((gx, 4.20), (gx, 5.80), stroke: 0.45pt + green_s)
  }
  for gy in (4.60, 5.00, 5.40) {
    line((10.80, gy), (12.80, gy), stroke: 0.45pt + green_s)
  }

  card(draw, (13.30, 4.15), (16.85, 6.05),
    small[读 $T_M + T_N$ 元素\
      完成 $T_M T_N$ 次乘加],
    bg: white, stroke_c: green_s)

  card(draw, (9.15, 0.55), (16.85, 3.65),
    [寄存器重用比达 $2 T_M T_N / (T_M + T_N)$\
     外层套 $B_M times B_N$ 片上缓存分块\
     片外读取缩减 $B$ 倍跨过屋顶拐点],
    bg: green_f, stroke_c: green_s)
})
