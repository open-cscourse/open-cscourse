// 标准多通道耦合卷积与深度可分离卷积两步解耦对照。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 上栏：标准多通道耦合卷积
  rect((0, 3.95), (15.80, 6.65), radius: 0.16, fill: slt_bg, stroke: 0.85pt + slt_s)
  content((7.90, 6.23), anchor: "center", small[标准多通道耦合卷积])

  box_node(draw, (0.45, 4.30), (3.55, 5.75), small[输入特征图\ $H times W times C_"in"$], bg: blue_bg, c: blue_s)
  line((3.55, 5.02), (4.35, 5.02), stroke: 0.9pt + ink, mark: arrow(ink))
  box_node(draw, (4.35, 4.30), (9.65, 5.75), small[$C_"out"$ 个三维核 $K times K times C_"in"$\ 空间与通道同步求和], bg: org_bg, c: org_s)
  line((9.65, 5.02), (10.45, 5.02), stroke: 0.9pt + ink, mark: arrow(ink))
  box_node(draw, (10.45, 4.30), (15.35, 5.75), small[输出 $H times W times C_"out"$\ 乘加量 $H W C_"in" C_"out" K^2$], bg: white, c: slt_s)

  // 下栏：深度可分离卷积两步解耦
  rect((0, 0), (15.80, 3.55), radius: 0.16, fill: slt_bg, stroke: 0.9pt + grn_s)
  content((7.90, 3.13), anchor: "center", small[深度可分离卷积两步解耦（压缩比 $1 / C_"out" + 1 / K^2$）])

  box_node(draw, (0.45, 0.40), (3.35, 2.55), small[输入特征图\ $H times W times C_"in"$], bg: blue_bg, c: blue_s)
  line((3.35, 1.48), (4.05, 1.48), stroke: 0.9pt + blue_s, mark: arrow(blue_s))
  box_node(draw, (4.05, 0.40), (7.95, 2.55), small[逐通道空间滤波\ $C_"in"$ 个 $K times K times 1$\ 乘加 $H W C_"in" K^2$], bg: blue_bg, c: blue_s)
  line((7.95, 1.48), (8.65, 1.48), stroke: 0.9pt + grn_s, mark: arrow(grn_s))
  box_node(draw, (8.65, 0.40), (12.45, 2.55), small[逐点通道投影\ $C_"out"$ 个 $1 times 1 times C_"in"$\ 乘加 $H W C_"in" C_"out"$], bg: grn_bg, c: grn_s)
  line((12.45, 1.48), (13.10, 1.48), stroke: 0.9pt + grn_s, mark: arrow(grn_s))
  box_node(draw, (13.10, 0.40), (15.35, 2.55), small[$K = 3$ 时\ 算力降至\ $1 / 8$ 至 $1 / 9$], bg: grn_bg, c: grn_s)
})
