// 五种架构配置在 64x128x128 矩阵乘微切片上的运算单元利用率与每乘加操作数读取次数。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左图：运算单元利用率 (%)；右图：每乘加数据通路读取操作数次数
  let rows = (
    ([标量无缓存], 0.5, 2.000, c_inter),
    ([标量 + L1], 6.5, 2.000, c_mem),
    ([标量零延迟], 14.2, 2.000, c_ctrl),
    ([16 宽向量], 13.1, 2.000, c_ctrl),
    ([16×16 矩阵 + 便笺], 87.5, 0.094, c_comp),
  )
  content((2.2, 0.55), small[*运算单元利用率（%）*])
  content((8.2, 0.55), small[*每乘加操作数读取次数*])
  for (i, (name, util, oprd, col)) in rows.enumerate() {
    let y = -i * 0.75
    content((-0.18, y + 0.22), anchor: "east", small(name))
    // 左条形图（满幅 4.2 cm 对应 100%）
    let w1 = calc.max(0.06, util / 100.0 * 4.0)
    rect((0, y), (w1, y + 0.44), fill: col.lighten(30%), stroke: 0.6pt + col)
    content((w1 + 0.14, y + 0.22), anchor: "west", tiny[#util%])
    // 右条形图（满幅 3.6 cm 对应 2.0）
    let x0 = 6.3
    let w2 = calc.max(0.08, oprd / 2.0 * 3.4)
    rect((x0, y), (x0 + w2, y + 0.44), fill: col.lighten(45%), stroke: 0.6pt + col)
    content((x0 + w2 + 0.14, y + 0.22), anchor: "west", tiny[#oprd])
  }
  line((0, -3.55), (4.4, -3.55), stroke: 0.7pt + ink)
  line((6.3, -3.55), (10.3, -3.55), stroke: 0.7pt + ink)
  content((2.2, -3.9), tiny[仅矩阵单元突破控制开销与带宽限制])
  content((8.3, -3.9), tiny[向量化无法降低操作数供给比])
})
