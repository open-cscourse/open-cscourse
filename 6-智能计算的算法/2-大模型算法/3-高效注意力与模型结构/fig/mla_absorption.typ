// 6.2.3 多头潜注意力 MLA 推理期矩阵吸收与解耦旋转位置编码双通路数据流图。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左侧输入
  bnode(draw, (0.0, 2.55), (2.2, 4.05), [当前输入 \ $x_t in RR^d$], fill: slate-f, stroke-c: slate-s)

  // 上通路：潜空间内容通道
  bnode(draw, (2.8, 4.55), (7.9, 6.15),
    [吸收查询投影 \ $tilde(q)_t^((r)) = x_t W^(Q,(r)) (W^(U K,(r)))^top$],
    fill: green-f, stroke-c: green-s)
  bnode(draw, (8.5, 4.65), (11.9, 6.15),
    [缓存共享潜向量 \ $c_j^(K V) in RR^(d_c)$],
    fill: blue-f, stroke-c: blue-s)
  bnode(draw, (8.5, 2.75), (11.9, 4.00),
    [潜空间内容内积 \ $tilde(q)_t^((r)) (c_j^(K V))^top$],
    fill: blue-f, stroke-c: blue-s)

  // 下通路：解耦旋转位置通道
  bnode(draw, (2.8, 0.45), (7.9, 2.05),
    [旋转位置查询 \ $q_t^(R,(r)) = "RoPE"(x_t W^(Q R,(r)))$],
    fill: orange-f, stroke-c: orange-s)
  bnode(draw, (8.5, 0.45), (11.9, 2.05),
    [缓存单头位置键 \ $k_j^R in RR^(d_h^R)$],
    fill: orange-f, stroke-c: orange-s)

  // 右侧得分融合与吸收输出
  bnode(draw, (12.5, 1.15), (17.7, 2.75),
    [双路相加缩放归一化 \ $alpha_(t,j)^((r)) = "Softmax"(s_(t,j)^((r)))$],
    fill: slate-f, stroke-c: slate-s)
  bnode(draw, (12.5, 4.15), (17.7, 5.95),
    [潜空间聚合与吸收输出 \ $(sum_j alpha_(t,j)^((r)) c_j^(K V)) (W^(U V,(r)) W_O^((r)))$],
    fill: green-f, stroke-c: green-s)

  // 连线
  line((1.1, 4.05), (1.1, 5.35), stroke: 0.75pt + green-s)
  line((1.1, 5.35), (2.8, 5.35), stroke: 0.75pt + green-s, mark: arr(green-s))
  line((1.1, 2.55), (1.1, 1.25), stroke: 0.75pt + orange-s)
  line((1.1, 1.25), (2.8, 1.25), stroke: 0.75pt + orange-s, mark: arr(orange-s))

  line((7.9, 5.10), (8.5, 3.55), stroke: 0.75pt + green-s, mark: arr(green-s))
  line((10.2, 4.65), (10.2, 4.00), stroke: 0.75pt + blue-s, mark: arr(blue-s))
  line((7.9, 1.25), (8.5, 1.25), stroke: 0.75pt + orange-s, mark: arr(orange-s))

  line((11.9, 3.35), (12.5, 2.25), stroke: 0.75pt + blue-s, mark: arr(blue-s))
  line((11.9, 1.25), (12.5, 1.65), stroke: 0.75pt + orange-s, mark: arr(orange-s))
  line((15.1, 2.75), (15.1, 4.15), stroke: 0.75pt + slate-s, mark: arr(slate-s))
  line((11.9, 5.40), (12.5, 5.20), stroke: 0.75pt + blue-s, mark: arr(blue-s))
})
