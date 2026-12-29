// 7.4.3 Winograd 分块放大时的范德蒙德条件数失稳边界与 NCHWc 向量化协同。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左面板：分块尺寸放大与范德蒙德数值失稳边界
  rect((0, 0), (9.65, 5.75), radius: 0.14, fill: slt_bg, stroke: 0.8pt + slt_s)
  content((4.82, 5.30), anchor: "center", small[*分块放大时的乘法加速与条件数恶化*])

  unit(draw, (0.40, 3.68), (9.25, 4.82),
    tiny[*$F(2 times 2, 3 times 3)$ 乘法加速 $2.25$ 倍* \ 插值节点 $0, plus.minus 1, infinity$，系数良态稳健],
    bg: grn_bg, c: grn_s, w: 0.8pt)

  unit(draw, (0.40, 2.26), (9.25, 3.40),
    tiny[*$F(4 times 4, 3 times 3)$ 乘法加速 $4.00$ 倍* \ 引入节点 $plus.minus 2$，FP16 需升 FP32 累加],
    bg: blue_bg, c: blue_s, w: 0.8pt)

  unit(draw, (0.40, 0.84), (9.25, 1.98),
    tiny[*$F(6 times 6, 3 times 3)$ 乘法加速 $5.06$ 倍* \ 范德蒙德条件数激增致有效数字抵消],
    bg: org_bg, c: org_s, w: 0.85pt)

  content((4.82, 0.38), anchor: "center", tiny(text(fill: org_s)[实范德蒙德条件数随阶数指数级攀升]))

  // 右面板：NCHWc 通道分块 SIMD 向量协同
  rect((10.15, 0), (17.50, 5.75), radius: 0.14, fill: slt_bg, stroke: 0.8pt + blue_s)
  content((13.82, 5.30), anchor: "center", small(text(fill: blue_s)[*NCHWc 通道分块向量协同*]))

  // 连续 c 通道微块示意
  for idx in range(4) {
    let x0 = 10.65 + idx * 1.58
    unit(draw, (x0, 3.55), (x0 + 1.48, 4.65),
      tiny[$c_#idx$],
      bg: blue_bg, c: blue_s, w: 0.75pt)
  }
  content((13.82, 3.12), anchor: "center", tiny[单像素连续打包 $c$ 通道填满 SIMD 寄存器])

  line((13.82, 2.84), (13.82, 2.28), stroke: 0.85pt + blue_s, mark: arrow(blue_s))

  unit(draw, (10.55, 0.84), (17.10, 2.22),
    tiny[*单指令并行正逆变换* \ 单条向量加减并行算 $c$ 通道 \ 单位步长连续读写免除转置],
    bg: grn_bg, c: grn_s, w: 0.8pt)
})
