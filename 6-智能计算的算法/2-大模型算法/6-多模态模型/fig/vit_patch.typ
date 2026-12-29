// 6.2.6 图 1 视觉 Transformer 无重叠图像分块线性投影与全局自注意力词元化流程。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左侧 3x3 图像分块网格 (0..2.85, 1.35..4.20)
  let gx = 0.0
  let gy = 1.35
  let cs = 0.95
  for r in range(3) {
    for c in range(3) {
      let idx = (2 - r) * 3 + c + 1
      rect((gx + c * cs, gy + r * cs), (gx + (c + 1) * cs - 0.08, gy + (r + 1) * cs - 0.08),
        radius: 0.08, fill: blue_fill, stroke: 0.75pt + blue_stroke)
      content((gx + (c + 0.5) * cs - 0.04, gy + (r + 0.5) * cs - 0.04), anchor: "center", tiny[$p_#idx$])
    }
  }
  content((1.38, 0.82), anchor: "center", small[输入图像 $H times W times C$])

  line((2.92, 2.75), (4.10, 2.75), stroke: 0.85pt + blue_stroke, mark: arrow(blue_stroke))
  content((3.51, 3.18), anchor: "center", small[切分展平])

  // 共享线性投影框
  box_node(draw, (4.15, 1.85), (8.65, 3.65),
    [共享线性块投影 $E$\
      #small[映射为 $N = H W \/ P^2$ 个块向量]],
    fill_c: blue_fill, stroke_c: blue_stroke)

  // 顶部位置编码注入框
  box_node(draw, (3.25, 4.45), (9.55, 5.65),
    [拼接汇聚词元加位置嵌入 $E_("pos")$],
    fill_c: orange_fill, stroke_c: orange_stroke)
  line((6.40, 4.45), (6.40, 3.68), stroke: 0.85pt + orange_stroke, mark: arrow(orange_stroke))

  line((8.65, 2.75), (9.65, 2.75), stroke: 0.85pt + grey_stroke, mark: arrow(grey_stroke))

  // L 层 Transformer 编码器框
  box_node(draw, (9.65, 1.85), (14.15, 3.65),
    [$L$ 层 Transformer 编码器\
      #small[首层即具全图全局感受野]],
    fill_c: grey_fill, stroke_c: grey_stroke)

  line((14.15, 2.75), (15.05, 2.75), stroke: 0.85pt + green_stroke, mark: arrow(green_stroke))

  // 输出视觉表征框
  box_node(draw, (15.05, 1.85), (17.75, 3.65),
    [输出表征\
      #small[$Z_L in RR^((N+1) times d)$]],
    fill_c: green_fill, stroke_c: green_stroke)

  content((10.90, 0.82), anchor: "center",
    small[$224 times 224$ 图像取分块 $P = 16$ 时，序列长度由 $50176$ 像素缩减至 $196$ 个视觉词元])
})
