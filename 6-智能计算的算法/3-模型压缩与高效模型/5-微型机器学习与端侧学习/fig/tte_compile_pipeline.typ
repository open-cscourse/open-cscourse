// 编译期静态端侧训练引擎的四步离线图优化流水线
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 0.2), (17.5, 6.0), radius: 0.16, fill: grey_f, stroke: 0.85pt + grey_s)
  content((8.75, 5.55), [CPU 主机离线编译四步流水线（Tiny Training Engine）])

  card(draw, (0.5, 3.25), (8.1, 4.95), [1. 离线展开反向图与 QAS\ 构建显式符号导数计算图\ 折叠 $s_W^(-2)$ 与 $(s_W s_x)^(-2)$ 步长], bg: blue_f, c: blue_s)

  card(draw, (9.4, 3.25), (17.0, 4.95), [2. 稀疏更新死节点裁剪\ 剥离截断点上游反向子图\ 前向仅保存通道切片 $x_(l,S)$], bg: blue_f, c: blue_s)

  card(draw, (9.4, 0.70), (17.0, 2.40), [3. 算子重排与原地更新\ 算出梯度当即原地改权重\ 免梯度区并立即释放 $x_(l,S)$], bg: green_f, c: green_s)

  card(draw, (0.5, 0.70), (8.1, 2.40), [4. 生存期装箱与代码生成\ 静态排布全图张量偏移\ 输出裸机定点 SIMD C 核], bg: green_f, c: green_s)

  line((8.15, 4.10), (9.35, 4.10), stroke: 0.95pt + blue_s, mark: arrow(blue_s))
  line((13.2, 3.20), (13.2, 2.45), stroke: 0.95pt + green_s, mark: arrow(green_s))
  line((9.35, 1.55), (8.15, 1.55), stroke: 0.95pt + green_s, mark: arrow(green_s))
})
