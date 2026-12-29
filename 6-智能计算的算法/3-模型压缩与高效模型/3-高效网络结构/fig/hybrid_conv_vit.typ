// 卷积与视觉自注意力分阶段混合金字塔及线性复杂度可分离自注意力。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 上栏：四阶段空间递减混合金字塔
  rect((0, 3.15), (16.15, 6.30), radius: 0.16, fill: slt_bg, stroke: 0.85pt + slt_s)
  content((8.08, 5.88), anchor: "center", small[四阶段空间递减卷积与注意力混合金字塔])

  box_node(draw, (0.35, 3.45), (3.85, 5.35), small[阶段 1（$H / 4$）\ 轻量或重参数卷积\ 局部平移等变偏置], bg: blue_bg, c: blue_s)
  line((3.85, 4.40), (4.35, 4.40), stroke: 0.85pt + ink, mark: arrow(ink))

  box_node(draw, (4.35, 3.55), (8.05, 5.25), small[阶段 2（$H / 8$）\ 倒置残差下采样\ 规避高分辨平方算力], bg: blue_bg, c: blue_s)
  line((8.05, 4.40), (8.55, 4.40), stroke: 0.85pt + org_s, mark: arrow(org_s))

  box_node(draw, (8.55, 3.55), (12.15, 5.25), small[阶段 3（$H / 16$）\ 局部卷积融合\ 轻量自注意力], bg: org_bg, c: org_s)
  line((12.15, 4.40), (12.65, 4.40), stroke: 0.85pt + grn_s, mark: arrow(grn_s))

  box_node(draw, (12.65, 3.75), (15.80, 5.05), small[阶段 4（$H / 32$）\ 紧凑网格全局建模], bg: grn_bg, c: grn_s)

  // 下栏：MobileViTv2 线性复杂度可分离自注意力
  rect((0, 0), (16.15, 2.75), radius: 0.16, fill: slt_bg, stroke: 0.9pt + grn_s)
  content((8.08, 2.34), anchor: "center", small[MobileViTv2 线性复杂度可分离自注意力（$O(N D)$）])

  box_node(draw, (0.40, 0.38), (3.50, 1.88), small[输入 $N$ 个词元\ $X in RR^(N times D)$], bg: white, c: slt_s)
  line((3.50, 1.13), (4.10, 1.13), stroke: 0.85pt + org_s, mark: arrow(org_s))

  box_node(draw, (4.10, 0.38), (7.85, 1.88), small[单通道潜分数\ 一维 Softmax 权重], bg: org_bg, c: org_s)
  line((7.85, 1.13), (8.45, 1.13), stroke: 0.85pt + grn_s, mark: arrow(grn_s))

  box_node(draw, (8.45, 0.38), (12.05, 1.88), small[加权归约上下文\ 唯一向量 $c_"ctx" in RR^D$], bg: grn_bg, c: grn_s)
  line((12.05, 1.13), (12.65, 1.13), stroke: 0.85pt + blue_s, mark: arrow(blue_s))

  box_node(draw, (12.65, 0.38), (15.75, 1.88), small[逐元素广播乘\ 免 $N times N$ 注意力阵], bg: blue_bg, c: blue_s)
})
