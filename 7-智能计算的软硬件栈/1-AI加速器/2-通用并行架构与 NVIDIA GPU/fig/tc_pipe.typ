// 张量核心同步装载与双缓冲异步流水的时间线对照（64x128x128 矩阵乘实测）。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  content((0.0, 3.45), anchor: "west", small[*同步装载（8704 拍，张量核心利用率 47.1%）*])
  for k in range(4) {
    let x = k * 2.5
    box_role(draw, (x, 2.6), (x + 1.2, 3.1), tiny[搬入 $k=#k$], role: c_dma, w: 0.7pt)
    box_role(draw, (x + 1.2, 2.6), (x + 2.4, 3.1), tiny[计算 $k=#k$], role: c_comp, w: 0.7pt)
  }
  box_role(draw, (10.0, 2.6), (10.7, 3.1), tiny[写回], role: c_inter, w: 0.7pt)

  content((0.0, 1.85), anchor: "west", small[*双缓冲异步流水（5632 拍，张量核心利用率 72.7%，加速 1.55 倍）*])
  // 上轨：TMA/异步搬运；下轨：张量核心计算
  content((-0.15, 1.25), anchor: "east", tiny[搬运])
  content((-0.15, 0.65), anchor: "east", tiny[计算])
  for k in range(4) {
    let x = k * 1.25
    box_role(draw, (x, 1.02), (x + 1.2, 1.48), tiny[搬 $k=#k$], role: c_dma, w: 0.7pt)
    box_role(draw, (x + 1.25, 0.42), (x + 2.45, 0.88), tiny[算 $k=#k$], role: c_comp, w: 0.7pt)
  }
  box_role(draw, (6.25, 0.42), (6.95, 0.88), tiny[写回], role: c_inter, w: 0.7pt)
  line((6.95, 0.3), (10.7, 0.3), stroke: (paint: c_ctrl, thickness: 0.8pt, dash: "dashed"))
  content((8.85, 0.55), tiny(text(fill: c_ctrl)[省去 3072 拍等待]))
})
