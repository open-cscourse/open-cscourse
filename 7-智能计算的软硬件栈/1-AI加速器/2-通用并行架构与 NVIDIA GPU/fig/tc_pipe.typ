// 张量核心同步装载与双缓冲异步流水的时间线对照（64x128x128 矩阵乘实测，code/gpu_sim.c）。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  content((0.0, 3.65), anchor: "west", small[*同步装载模式（8704 拍，张量核心利用率 47.1%）*])
  content((-0.2, 3.02), anchor: "east", tiny[单轨])
  for k in range(4) {
    let x = k * 2.55
    box_role(draw, (x, 2.74), (x + 1.22, 3.3), tiny[搬入 $k=#k$], role: c_dma, w: 0.75pt)
    box_role(draw, (x + 1.26, 2.74), (x + 2.5, 3.3), tiny[计算 $k=#k$], role: c_comp, w: 0.75pt)
  }
  box_role(draw, (10.22, 2.74), (11.1, 3.3), tiny[写回], role: c_inter, w: 0.75pt)

  line((0.0, 2.38), (11.1, 2.38), stroke: (paint: luma(200), thickness: 0.6pt, dash: "dashed"))

  content((0.0, 2.02), anchor: "west", small[*双缓冲异步流水（5632 拍，张量核心利用率 72.7%，加速 1.55 倍）*])
  content((-0.2, 1.38), anchor: "east", tiny[TMA 搬运])
  content((-0.2, 0.68), anchor: "east", tiny[张量核心])
  for k in range(4) {
    let x = k * 1.28
    box_role(draw, (x, 1.12), (x + 1.22, 1.64), tiny[搬入 $k=#k$], role: c_dma, w: 0.75pt)
    box_role(draw, (x + 1.28, 0.42), (x + 2.5, 0.94), tiny[计算 $k=#k$], role: c_comp, w: 0.75pt)
  }
  box_role(draw, (6.42, 0.42), (7.3, 0.94), tiny[写回], role: c_inter, w: 0.75pt)
  line((7.45, 0.68), (11.1, 0.68), stroke: 0.9pt + c_ctrl, mark: (start: "<", end: ">", fill: c_ctrl, scale: 0.5))
  content((9.28, 0.96), tiny(text(fill: c_ctrl)[*省去 3072 拍空等（隐藏全部中间块搬运）*]))
})
