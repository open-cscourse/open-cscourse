// 6.2.3 选择性状态空间 Mamba 零阶保持离散化与对数深度并行关联前缀扫描树图。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 上半部：选择性离散化流水线
  bnode(draw, (0.20, 4.95), (3.40, 6.35),
    [输入词元 \ $x_t in RR^d$],
    fill: slate-f, stroke-c: slate-s)
  bnode(draw, (4.10, 4.95), (8.55, 6.35),
    [动态选择性投影 \ $Delta_t, B_t, C_t = f(x_t)$],
    fill: orange-f, stroke-c: orange-s)
  bnode(draw, (9.25, 4.95), (13.70, 6.35),
    [零阶保持离散化 \ $p_t = (overline(A)_t, overline(B)_t x_t)$],
    fill: blue-f, stroke-c: blue-s)
  bnode(draw, (14.40, 4.95), (17.55, 6.35),
    [状态读取 \ $y_t = C_t h_t$],
    fill: green-f, stroke-c: green-s)

  line((3.40, 5.65), (4.10, 5.65), stroke: 0.75pt + orange-s, mark: arr(orange-s))
  line((8.55, 5.65), (9.25, 5.65), stroke: 0.75pt + blue-s, mark: arr(blue-s))
  line((13.70, 5.65), (14.40, 5.65), stroke: 0.75pt + green-s, mark: arr(green-s))

  // 下半部：Kogge-Stone 对数深度并行关联前缀扫描树（4 时间步示意）
  bnode(draw, (0.20, 3.20), (3.20, 4.15), [初始二元组], fill: slate-f, stroke-c: slate-s)
  bnode(draw, (0.20, 1.70), (3.20, 2.65), [跨度 1 复合], fill: blue-f, stroke-c: blue-s)
  bnode(draw, (0.20, 0.20), (3.20, 1.15), [跨度 2 复合], fill: green-f, stroke-c: green-s)

  let cxs = (5.30, 8.90, 12.50, 16.10)
  let r0 = ([$p_0$], [$p_1$], [$p_2$], [$p_3$])
  let r1 = ([$p_0$], [$p_1 compose p_0$], [$p_2 compose p_1$], [$p_3 compose p_2$])
  let r2 = ([$h_0$], [$h_1$], [$h_2 = p_(2:0)$], [$h_3 = p_(3:0)$])

  for i in range(4) {
    let cx = cxs.at(i)
    bnode(draw, (cx - 1.35, 3.20), (cx + 1.35, 4.15), r0.at(i), fill: slate-f, stroke-c: slate-s)
    bnode(draw, (cx - 1.35, 1.70), (cx + 1.35, 2.65), r1.at(i), fill: blue-f, stroke-c: blue-s)
    bnode(draw, (cx - 1.35, 0.20), (cx + 1.35, 1.15), r2.at(i), fill: green-f, stroke-c: green-s)

    line((cx, 3.20), (cx, 2.65), stroke: 0.7pt + slate-s, mark: arr(slate-s))
    line((cx, 1.70), (cx, 1.15), stroke: 0.7pt + blue-s, mark: arr(blue-s))
    if i >= 1 {
      line((cxs.at(i - 1) + 0.35, 3.20), (cx - 0.35, 2.65), stroke: 0.75pt + blue-s, mark: arr(blue-s))
    }
    if i >= 2 {
      line((cxs.at(i - 2) + 0.55, 1.70), (cx - 0.55, 1.15), stroke: 0.75pt + green-s, mark: arr(green-s))
    }
  }
})
