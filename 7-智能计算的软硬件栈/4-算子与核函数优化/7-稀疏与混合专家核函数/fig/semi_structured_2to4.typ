// 硬件 2:4 半结构化稀疏权重打包与四选二多路选择器数据通路图
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  // 左列 离线权重打包
  card(draw, (0.0, 4.25), (5.2, 5.8), [剪枝权重四元组\ `[1.5, 0.0, -0.8, 0.0]`], bg: gry_f, c: gry_s)
  line((2.6, 4.25), (2.6, 3.72), stroke: 0.8pt + blue_s, mark: arr(blue_s))

  card(draw, (0.0, 2.2), (5.2, 3.68), text(fill: blue_s)[半宽压缩值 `w_comp`\ `[1.5, -0.8]`], bg: blue_f, c: blue_s)
  card(draw, (0.0, 0.35), (5.2, 1.85), text(fill: org_s)[两位列索引（4 比特）\ 槽位偏移 `[0, 2]`], bg: org_f, c: org_s)

  // 中列 四选二硬件多路选择器
  card(draw, (6.1, 4.25), (11.3, 5.8), [稠密激活四元组\ `[x0, x1, x2, x3]`], bg: gry_f, c: gry_s)
  line((8.7, 4.25), (8.7, 3.35), stroke: 0.8pt + gry_s, mark: arr(gry_s))

  card(
    draw,
    (6.1, 1.25),
    (11.3, 3.3),
    text(fill: org_s)[硬件 4 选 2 多路选择器\ 按两位索引选通 `[x0, x2]`\ 跳过零权重对应项],
    bg: org_f,
    c: org_s,
  )
  line((5.2, 1.1), (6.08, 1.85), stroke: 0.85pt + org_s, mark: arr(org_s))

  // 右列 稀疏张量核心乘加与存储收益
  card(
    draw,
    (12.2, 2.55),
    (17.4, 4.75),
    text(fill: grn_s)[稀疏张量核心乘加\ `1.5·x0 - 0.8·x2`\ 单拍归约，算力翻倍],
    bg: grn_f,
    c: grn_s,
  )
  card(
    draw,
    (12.2, 0.35),
    (17.4, 1.95),
    text(fill: blue_s)[FP16 占 36 / 64 比特\ 节省 43.75% 权重显存],
    bg: blue_f,
    c: blue_s,
  )

  line((5.2, 2.94), (12.18, 3.95), stroke: 0.85pt + blue_s, mark: arr(blue_s))
  line((11.3, 2.28), (12.18, 3.25), stroke: 0.85pt + org_s, mark: arr(org_s))
})
