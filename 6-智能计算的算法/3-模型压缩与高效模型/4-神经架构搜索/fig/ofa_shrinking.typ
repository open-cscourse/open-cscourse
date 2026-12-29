// 一次训练全能网络的四阶段渐进式收缩与权重切片。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *
  let bw = 4.0
  let gap = 0.5
  let W = 4 * bw + 3 * gap

  box_node(draw, (0.0, 1.85), (4.0, 4.45),
    [完整最大母网 \ #small[深度 $4$ 核 $7 times 7$] \ #small[最大扩展比 $6$]],
    fill_c: blue_f, stroke_c: blue_s)

  box_node(draw, (4.5, 1.85), (8.5, 4.45),
    [解锁弹性核宽 \ #small[中心核块切片] \ #small[乘线性变换阵]],
    fill_c: blue_f, stroke_c: blue_s)

  box_node(draw, (9.0, 1.85), (13.0, 4.45),
    [解锁弹性深度 \ #small[执行前 $d$ 个块] \ #small[跳过尾部深层]],
    fill_c: green_f, stroke_c: green_s)

  box_node(draw, (13.5, 1.85), (17.5, 4.45),
    [解锁弹性通道 \ #small[$L_1$ 范数降序排] \ #small[截取前列主干]],
    fill_c: green_f, stroke_c: green_s)

  for i in range(3) {
    let xf = (i + 1) * bw + i * gap
    let xt = (i + 1) * (bw + gap)
    line((xf, 3.15), (xt, 3.15), stroke: 0.9pt + blue_s, mark: arrow(blue_s))
  }

  // 顶部在线蒸馏教师连接
  line((2.0, 4.45), (2.0, 5.5), (4.4, 5.5), stroke: 0.9pt + orange_s)
  box_node(draw, (4.4, 4.95), (13.1, 6.05),
    [最大母网固定提供软标签在线蒸馏监督],
    fill_c: orange_f, stroke_c: orange_s)
  line((13.1, 5.5), (15.5, 5.5), (15.5, 4.45), stroke: 0.9pt + orange_s, mark: arrow(orange_s))
  line((6.5, 4.95), (6.5, 4.45), stroke: 0.9pt + orange_s, mark: arrow(orange_s))
  line((11.0, 4.95), (11.0, 4.45), stroke: 0.9pt + orange_s, mark: arrow(orange_s))

  // 底部免重训抽取
  line((W / 2, 1.85), (W / 2, 1.3), stroke: 0.9pt + green_s, mark: arrow(green_s))
  box_node(draw, (0.0, 0.15), (W, 1.3),
    [单次超网训练覆盖逾 $10^(19)$ 种子网，按芯片约束直接截取免微调部署],
    fill_c: slate_f, stroke_c: slate_s)
})
