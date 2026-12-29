// 图 7：TIES 参数空间三步去冲突多专家模型合并
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (17.6, 5.6), radius: 0.14, fill: white, stroke: 0.8pt + slate_s)

  // 阶段 0：同源任务向量
  box_node(draw, (0.35, 3.95), (4.05, 5.10),
    tiny[同源任务向量 \ $tau_k = theta_k - theta_"pre"$],
    fill_c: slate_f, stroke_c: slate_s, w: 0.75pt)
  box_node(draw, (0.35, 0.50), (4.05, 3.65),
    tiny[专家 1 为 $+0.80, +0.02$ \ 专家 2 为 $+0.60, -0.01$ \ 专家 3 为 $-0.50, +0.01$],
    fill_c: white, stroke_c: slate_s, w: 0.75pt)

  line((4.05, 2.80), (4.55, 2.80), stroke: 0.8pt + blue_s, mark: arrow(blue_s))

  // 阶段 1：幅值修剪 Trim
  box_node(draw, (4.55, 3.95), (8.55, 5.10),
    tiny[第一步 幅值修剪 \ 仅留前 $p%$ 显著项],
    fill_c: blue_f, stroke_c: blue_s, w: 0.75pt)
  box_node(draw, (4.55, 0.50), (8.55, 3.65),
    tiny[坐标 1 留 $+0.8, +0.6, -0.5$ \ 坐标 2 微小噪声归零 \ 阻断冗余扰动累加],
    fill_c: blue_f, stroke_c: blue_s, w: 0.75pt)

  line((8.55, 2.80), (9.05, 2.80), stroke: 0.8pt + orange_s, mark: arrow(orange_s))

  // 阶段 2：共识主符号选举 Elect Sign
  box_node(draw, (9.05, 3.95), (13.05, 5.10),
    tiny[第二步 主符号选举 \ 按总幅值定占优方向],
    fill_c: orange_f, stroke_c: orange_s, w: 0.75pt)
  box_node(draw, (9.05, 0.50), (13.05, 3.65),
    tiny[汇总代数和 \ $0.8 + 0.6 - 0.5 = +0.9$ \ 选定主符号 $gamma_1 = +1$],
    fill_c: orange_f, stroke_c: orange_s, w: 0.75pt)

  line((13.05, 2.80), (13.55, 2.80), stroke: 0.8pt + green_s, mark: arrow(green_s))

  // 阶段 3：同号不相交均值合并 Disjoint Merge
  box_node(draw, (13.55, 3.95), (17.25, 5.10),
    tiny[第三步 同号均值 \ 消除正负拉锯抵消],
    fill_c: green_f, stroke_c: green_s, w: 0.75pt)
  box_node(draw, (13.55, 0.50), (17.25, 3.65),
    tiny[剔除冲突项 $-0.5$ \ 均值 $(0.8 + 0.6) / 2 = +0.7$ \ 回加 $theta_"pre" + lambda overline(tau)$],
    fill_c: green_f, stroke_c: green_s, w: 0.75pt)
})
