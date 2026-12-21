// 几何微架构对比：二维 16x16 脉动阵列（时间归约，左）vs 等轴三维 16x16x16 Cube（空间归约，右）。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左侧：二维平面 16x16 脉动阵列
  content((2.65, 4.35), small[*二维 16×16 脉动阵列（时间归约）*])
  box_role(draw, (0.2, 1.8), (1.25, 3.6), align(center)[#tiny[每拍\ 16 元素\ 256 位]], role: c_mem, w: 0.7pt)
  for r in range(4) {
    let y = 3.2 - r * 0.42
    line((1.25, y + 0.16), (1.72, y + 0.16), stroke: 0.7pt + c_mem, mark: arrow(c_mem))
    for c in range(4) {
      let x = 1.78 + c * 0.56
      rect((x, y), (x + 0.44, y + 0.32), radius: 0.04, fill: c_mem.lighten(75%), stroke: 0.6pt + c_mem)
    }
  }
  content((2.9, 1.56), tiny[归约沿列走 16 拍（含 30 拍填充排空）])
  rect((0.2, 0.3), (5.05, 1.2), radius: 0.08, fill: c_mem.lighten(90%), stroke: 0.7pt + c_mem)
  content((2.62, 0.75), align(center)[#tiny[256 乘法器，操作数复用 16 倍] \ #tiny[微切片 *6016 拍*（利用率 68.1%）]])

  line((5.55, 0.2), (5.55, 4.45), stroke: (paint: luma(195), thickness: 0.7pt, dash: "dashed"))

  // 右侧：等轴三维 16x16x16 Cube 立方体几何示意
  let rx = 6.1
  content((rx + 3.25, 4.35), small[*三维 16×16×16 Cube（空间归约）*])
  // 左侧输入面：16x16 矩阵块（4096 位/拍）
  box_role(draw, (rx, 1.7), (rx + 1.55, 3.65), align(center)[#tiny[*L0A 供数*] \ #tiny[每拍整块\ 16×16 FP16\ *4096 位*]], role: c_dma, w: 0.8pt)
  line((rx + 1.55, 2.65), (rx + 2.35, 2.65), stroke: 1.2pt + c_dma, mark: arrow(c_dma))

  // 画等轴 3D 立方体（前表面 + 顶面 + 右侧面，内部刻画 4x4 格线）
  let x0 = rx + 2.45
  let y0 = 1.65
  let s = 1.9
  let dx = 0.72
  let dy = 0.52
  // 顶面
  line((x0, y0 + s), (x0 + dx, y0 + s + dy), (x0 + s + dx, y0 + s + dy), (x0 + s, y0 + s), close: true,
    fill: c_comp.lighten(72%), stroke: 0.8pt + c_comp)
  // 右侧面
  line((x0 + s, y0), (x0 + s + dx, y0 + dy), (x0 + s + dx, y0 + s + dy), (x0 + s, y0 + s), close: true,
    fill: c_comp.lighten(55%), stroke: 0.8pt + c_comp)
  // 前表面（4x4 网格代表 256 棵 16 路加法树）
  rect((x0, y0), (x0 + s, y0 + s), fill: c_comp.lighten(84%), stroke: 0.9pt + c_comp)
  for i in (1, 2, 3) {
    let f = i / 4.0 * s
    line((x0 + f, y0), (x0 + f, y0 + s), stroke: 0.45pt + c_comp)
    line((x0, y0 + f), (x0 + s, y0 + f), stroke: 0.45pt + c_comp)
    // 深度切片线
    let fd = i / 4.0
    line((x0 + s + fd * dx, y0 + fd * dy), (x0 + s + fd * dx, y0 + s + fd * dy), stroke: 0.4pt + c_comp)
    line((x0 + fd * dx, y0 + s + fd * dy), (x0 + s + fd * dx, y0 + s + fd * dy), stroke: 0.4pt + c_comp)
  }
  content((x0 + s / 2, y0 + s / 2), align(center)[#small[*$16^3$*] \ #tiny[4096 MAC/拍]])
  // 维度标注
  content((x0 + s + dx + 0.75, y0 + s / 2 + 0.35), align(center)[#tiny[空间深度 16] \ #tiny[单拍树归约] \ #tiny[零填充排空]])

  rect((rx, 0.3), (rx + 6.45, 1.2), radius: 0.08, fill: c_comp.lighten(90%), stroke: 0.75pt + c_comp)
  content((rx + 3.22, 0.75), align(center)[#tiny[4096 乘法器（16×），复用仍为 16 倍（边长守恒）] \ #tiny[微切片骤降至 *256 拍*（利用率 100.0%，缩短 23.5×）]])
})
