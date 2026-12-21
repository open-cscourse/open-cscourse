// 阵列边长放大时微切片吞吐倒挂（左）与窄维度 64x64 映射进 128x128 vs 256x256 的有效单元占比（右）。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左侧：微切片有效吞吐（MAC/拍）
  content((2.8, 4.15), small[*微切片有效吞吐（MAC/拍）*])
  let rows = (
    ([16 × 16], 174.3, [68.1%], c_mem),
    ([64 × 64], 1379.7, [33.7%], c_mem),
    ([128 × 128], 3297.4, [20.1%], c_comp),
    ([256 × 256], 1826.8, [2.8%], c_ctrl),
  )
  for (i, (lbl, tput, u, col)) in rows.enumerate() {
    let y = 3.12 - i * 0.78
    content((1.45, y + 0.24), anchor: "east", tiny(lbl))
    let w = calc.max(0.18, tput / 3500.0 * 3.1)
    rect((1.6, y), (1.6 + w, y + 0.46), fill: col.lighten(30%), stroke: 0.7pt + col)
    content((1.6 + w + 0.14, y + 0.24), anchor: "west", tiny[#tput（#u）])
  }
  content((3.1, 0.3), tiny[边长从 128 扩至 256，算力翻 4 倍吞吐反降 45%])

  line((6.65, 0.2), (6.65, 4.25), stroke: (paint: luma(195), thickness: 0.7pt, dash: "dashed"))

  // 右侧：几何填充占比对比（64x64 映射进 128x128 vs 256x256）
  let rx = 7.2
  content((rx + 2.65, 4.15), small[*窄算子（64 × 64）形状因子几何对比*])
  // 128x128 框：2x2 格，1 格有效（25%）
  content((rx + 0.95, 3.72), tiny[*128 × 128（25% 有效）*])
  rect((rx + 0.15, 1.85), (rx + 1.75, 3.45), fill: luma(240), stroke: 0.75pt + ink)
  rect((rx + 0.15, 2.65), (rx + 0.95, 3.45), fill: c_comp.lighten(30%), stroke: 0.75pt + c_comp)
  content((rx + 0.55, 3.05), tiny(text(fill: white)[*64²*]))
  content((rx + 0.95, 1.52), tiny[总利用率 5.0%])

  // 256x256 框：4x4 格，仅左上 1 格有效（6.25%）
  let rx2 = rx + 2.85
  content((rx2 + 1.15, 3.72), tiny(text(fill: c_ctrl)[*256 × 256（仅 6.25%）*]))
  rect((rx2 + 0.15, 1.45), (rx2 + 2.15, 3.45), fill: luma(240), stroke: 0.75pt + ink)
  rect((rx2 + 0.15, 2.95), (rx2 + 0.65, 3.45), fill: c_ctrl.lighten(30%), stroke: 0.75pt + c_ctrl)
  content((rx2 + 1.15, 1.12), tiny(text(fill: c_ctrl)[总利用率暴跌至 0.7%]))

  content((rx + 2.65, 0.3), tiny[TPU v2 起回调至 128×128，生产利用率 20% → 51%])
})
