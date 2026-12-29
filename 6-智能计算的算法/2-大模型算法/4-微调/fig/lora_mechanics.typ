// 图 4：LoRA 非对称初始化破鞍点与部署期原位线性合并
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：训练期非对称初始化与旁路前反向
  rect((0, 0), (10.4, 6.2), radius: 0.14, fill: white, stroke: 0.8pt + slate_s)
  content((5.2, 5.75), anchor: "center", small[训练期并联旁路与非对称初始化])

  box_node(draw, (1.1, 4.55), (9.3, 5.40),
    tiny[输出汇合 $y = W_0 x + alpha / r B (A x)$（首步零扰动）],
    fill_c: green_f, stroke_c: green_s, w: 0.75pt)

  box_node(draw, (0.4, 1.85), (4.5, 4.00),
    tiny[冻结预训练主干 \ $W_0 in RR^(d_"out" times d_"in")$ \ 不维护优化器状态],
    fill_c: slate_f, stroke_c: slate_s, w: 0.75pt)

  box_node(draw, (5.1, 3.10), (10.0, 4.15),
    tiny[升维 $B = 0 in RR^(d_"out" times r)$ \ 首步 $nabla_B cal(L) != 0$ 破鞍点],
    fill_c: orange_f, stroke_c: orange_s, w: 0.75pt)

  box_node(draw, (5.1, 1.70), (10.0, 2.75),
    tiny[降维 $A tilde cal(N)(0, sigma^2) in RR^(r times d_"in")$ \ 瓶颈激活 $h = A x != 0$],
    fill_c: blue_f, stroke_c: blue_s, w: 0.75pt)

  box_node(draw, (1.9, 0.35), (8.5, 1.20),
    tiny[输入激活向量 $x in RR^(d_"in")$（秩 $r << d_"in"$）],
    fill_c: slate_f, stroke_c: slate_s, w: 0.75pt)

  line((3.8, 1.20), (2.45, 1.85), stroke: 0.75pt + slate_s, mark: arrow(slate_s))
  line((6.6, 1.20), (7.55, 1.70), stroke: 0.75pt + blue_s, mark: arrow(blue_s))
  line((7.55, 2.75), (7.55, 3.10), stroke: 0.75pt + blue_s, mark: arrow(blue_s))
  line((2.45, 4.00), (4.0, 4.55), stroke: 0.75pt + slate_s, mark: arrow(slate_s))
  line((7.55, 4.15), (6.4, 4.55), stroke: 0.75pt + orange_s, mark: arrow(orange_s))

  // 右栏：部署期原位线性合并与多租户共享
  rect((10.9, 0), (17.6, 6.2), radius: 0.14, fill: white, stroke: 0.8pt + slate_s)
  content((14.25, 5.75), anchor: "center", small[部署期离线合并与插件切换])

  box_node(draw, (11.3, 3.95), (17.2, 5.25),
    tiny[离线矩阵原位相加 \ $W_"merged" = W_0 + alpha / r B A$],
    fill_c: blue_f, stroke_c: blue_s, w: 0.75pt)
  line((14.25, 3.95), (14.25, 3.50), stroke: 0.75pt + green_s, mark: arrow(green_s))

  box_node(draw, (11.3, 2.15), (17.2, 3.45),
    tiny[线上单次矩阵乘 $W_"merged" x$ \ 零额外算子延迟与显存],
    fill_c: green_f, stroke_c: green_s, w: 0.75pt)

  box_node(draw, (11.3, 0.40), (17.2, 1.75),
    tiny[多租户服务常驻单份 $W_0$ \ 按请求动态叠加数十 MB $(B_i, A_i)$],
    fill_c: slate_f, stroke_c: slate_s, w: 0.75pt)
})
