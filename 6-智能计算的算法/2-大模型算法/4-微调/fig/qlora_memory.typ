// 图 5：QLoRA 存储计算精度分离架构与 700 亿参数显存账本对比
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：存储与计算精度分离架构
  rect((0, 0), (10.3, 6.2), radius: 0.14, fill: white, stroke: 0.8pt + slate_s)
  content((5.15, 5.75), anchor: "center", small[QLoRA 存储与计算精度分离])

  box_node(draw, (0.35, 3.70), (4.80, 5.25),
    tiny[冻结主干 NF4 存储 \ 64 权重分块量化 \ 均摊 4.127 bit/参数],
    fill_c: blue_f, stroke_c: blue_s, w: 0.75pt)

  box_node(draw, (0.35, 1.95), (4.80, 3.30),
    tiny[双重量化缩放常数 \ 一级 FP8 配二级 FP32],
    fill_c: slate_f, stroke_c: slate_s, w: 0.75pt)

  line((4.80, 4.45), (5.45, 4.45), stroke: 0.75pt + green_s, mark: arrow(green_s))
  line((4.80, 2.65), (5.45, 4.10), stroke: 0.75pt + slate_s, mark: arrow(slate_s))

  box_node(draw, (5.45, 3.70), (9.95, 5.25),
    tiny[片上即时反量化 BF16 \ 执行前反向矩阵乘 \ 算完即释放临时块],
    fill_c: green_f, stroke_c: green_s, w: 0.75pt)

  box_node(draw, (5.45, 1.95), (9.95, 3.30),
    tiny[BF16 可训 LoRA 旁路 \ 专一承接反向梯度],
    fill_c: orange_f, stroke_c: orange_s, w: 0.75pt)

  box_node(draw, (0.35, 0.35), (9.95, 1.65),
    tiny[统一虚拟内存分页优化器 \ 激活峰值时透明换出至主机内存],
    fill_c: slate_f, stroke_c: slate_s, w: 0.75pt)

  // 右栏：700 亿参数静态训练显存账本
  rect((10.75, 0), (17.6, 6.2), radius: 0.14, fill: white, stroke: 0.8pt + slate_s)
  content((14.175, 5.75), anchor: "center", small[70B 静态训练显存对比])

  box_node(draw, (11.10, 4.05), (17.25, 5.25),
    tiny[全参数混合精度微调 \ 1120.00 GB（每参数 16 B）],
    fill_c: orange_f, stroke_c: orange_s, w: 0.75pt)

  box_node(draw, (11.10, 2.25), (17.25, 3.55),
    tiny[半精度主干 BF16 LoRA \ 142.56 GB（主干占 140 GB）],
    fill_c: blue_f, stroke_c: blue_s, w: 0.75pt)

  box_node(draw, (11.10, 0.40), (17.25, 1.80),
    tiny[NF4 双重量化 QLoRA \ 38.67 GB（单张 48 GB 卡可训）],
    fill_c: green_f, stroke_c: green_s, w: 0.75pt)
})
