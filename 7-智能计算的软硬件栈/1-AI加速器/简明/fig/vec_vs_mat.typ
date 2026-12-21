// 硬件数据通路对比：一维 16 宽向量单元（左）vs 二维 16x16 矩阵乘加阵列（右）。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左侧：16 宽 SIMD 向量单元示意（以 4 组示意 16 通道）
  content((2.65, 4.45), small[*一维向量单元（16 通道 SIMD）*])
  // 顶部操作数供给总线：A 与 B 各 16 条
  box_role(draw, (0.2, 3.65), (5.1, 4.12), tiny[每拍读入 16 个 $X$ 与 16 个 $W$（共 32 元素）], role: c_mem, w: 0.7pt)
  for i in (0, 1, 3) {
    let x = 0.75 + i * 1.25
    line((x, 3.65), (x, 3.18), stroke: 0.8pt + c_mem, mark: arrow(c_mem))
    box_role(draw, (x - 0.36, 2.65), (x + 0.36, 3.16), tiny[$times$], role: c_ctrl, w: 0.7pt)
    line((x, 2.65), (2.65, 2.08), stroke: 0.7pt + c_ctrl)
  }
  content((3.25, 2.9), small[……])
  content((3.25, 3.38), tiny[共 16 路乘法器])
  box_role(draw, (1.15, 1.55), (4.15, 2.08), tiny[4 级加法归约树 → 1 标量累加], role: c_ctrl, w: 0.8pt)
  // 底部量化结论
  rect((0.2, 0.22), (5.1, 1.22), radius: 0.08, fill: c_ctrl.lighten(90%), stroke: 0.7pt + c_ctrl)
  content((2.65, 0.72), align(center)[#tiny[吞吐 2.10 MAC/拍，利用率仍仅 *13.1%*] \ #tiny[每乘加操作数读取锁定 *2.000 次*（带宽同比例膨胀）]])

  // 中间分隔
  line((5.65, 0.2), (5.65, 4.55), stroke: (paint: luma(195), thickness: 0.7pt, dash: "dashed"))

  // 右侧：二维 16x16 矩阵阵列示意（以 4x4 格示意 16x16）
  let rx = 6.2
  content((rx + 3.1, 4.45), small[*二维矩阵单元（16×16 阵列 + 32×32 便笺）*])
  // 左侧 16 条输入通路
  box_role(draw, (rx, 1.65), (rx + 1.45, 3.95), align(center)[#tiny[*16 条*] \ #tiny[输入通路] \ #tiny[每拍喂入] \ #tiny[16 元素]], role: c_mem, w: 0.7pt)
  // 4x4 阵列格子
  for r in range(4) {
    let y = 3.45 - r * 0.56
    line((rx + 1.45, y + 0.22), (rx + 1.95, y + 0.22), stroke: 0.7pt + c_mem, mark: arrow(c_mem))
    for c in range(4) {
      let x = rx + 2.0 + c * 0.68
      rect((x, y), (x + 0.54, y + 0.44), radius: 0.05, fill: c_comp.lighten(82%), stroke: 0.7pt + c_comp)
      content((x + 0.27, y + 0.22), tiny[MAC])
    }
  }
  // 右侧标注
  content((rx + 5.55, 2.85), align(center)[#tiny[*256 个乘加*] \ #tiny[共用 16 入] \ #tiny[16 出通路] \ #tiny[算力 $prop n^2$] \ #tiny[通路 $prop n$]])
  // 底部量化结论
  rect((rx, 0.22), (rx + 6.3, 1.22), radius: 0.08, fill: c_comp.lighten(90%), stroke: 0.7pt + c_comp)
  content((rx + 3.15, 0.72), align(center)[#tiny[指令由 738 万骤降至 *712 条*，利用率跃至 *87.5%*] \ #tiny[每乘加操作数读取由 2.000 降至 *0.094 次*（降 21 倍）]])
})
