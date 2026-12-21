// 同步原语位置（左：两轨时间线对照）与算子融合（右：HBM 往返数据流对照），数据由 code/prog_sim.c 测得。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左侧：同步位置时间线（sync 在计算前 7552 拍 vs sync 在计算后 5248 拍）
  content((2.95, 4.25), small[*同步位置决定搬运能否藏进计算*])
  content((0.0, 3.62), anchor: "west", tiny[*sync 在计算前（7552 拍，利用率 54.2%）*])
  for k in range(3) {
    let x = k * 1.92
    box_role(draw, (x, 3.0), (x + 0.78, 3.4), tiny[搬#k], role: c_dma, w: 0.6pt)
    box_role(draw, (x + 0.82, 3.0), (x + 1.85, 3.4), tiny[算#k], role: c_comp, w: 0.6pt)
  }
  content((0.0, 2.42), anchor: "west", tiny[*sync 在计算后（5248 拍，利用率 78.0%，加速 1.44×）*])
  for k in range(3) {
    let x = k * 1.08
    box_role(draw, (x, 1.8), (x + 0.78, 2.18), tiny[搬#k], role: c_dma, w: 0.6pt)
    box_role(draw, (x + 0.82, 1.25), (x + 1.85, 1.63), tiny[算#k], role: c_comp, w: 0.6pt)
  }
  content((2.95, 0.55), tiny[仅挪动一行同步，耗时缩短 30.5%])

  line((6.25, 0.2), (6.25, 4.35), stroke: (paint: luma(195), thickness: 0.7pt, dash: "dashed"))

  // 右侧：非融合 vs 融合数据流路径（明确看出消除中间 HBM 往返）
  let rx = 6.7
  content((rx + 2.95, 4.25), small[*线性加激活融合消除中间出片*])
  // 非融合：GEMM -> HBM -> ReLU -> HBM
  content((rx, 3.62), anchor: "west", tiny(text(fill: c_ctrl)[*非融合两核（6736 拍，片外 180 KB）*]))
  box_role(draw, (rx, 2.88), (rx + 1.25, 3.4), tiny[GEMM], role: c_comp, w: 0.7pt)
  line((rx + 1.25, 3.14), (rx + 1.72, 3.14), stroke: 0.8pt + c_ctrl, mark: arrow(c_ctrl))
  box_role(draw, (rx + 1.76, 2.88), (rx + 3.05, 3.4), tiny[*HBM 中转*], role: c_ctrl, w: 0.8pt, dashed: true)
  line((rx + 3.05, 3.14), (rx + 3.52, 3.14), stroke: 0.8pt + c_ctrl, mark: arrow(c_ctrl))
  box_role(draw, (rx + 3.56, 2.88), (rx + 4.7, 3.4), tiny[ReLU], role: c_mem, w: 0.7pt)
  line((rx + 4.7, 3.14), (rx + 5.15, 3.14), stroke: 0.8pt + c_inter, mark: arrow(c_inter))
  box_role(draw, (rx + 5.18, 2.88), (rx + 6.0, 3.4), tiny[HBM], role: c_inter, w: 0.7pt)

  // 融合：GEMM + ReLU 在片上 SRAM 内直接完成 -> HBM
  content((rx, 2.2), anchor: "west", tiny(text(fill: c_dma)[*融合单核（5512 拍，片外 147 KB，双降 18.2%）*]))
  rect((rx, 1.22), (rx + 4.15, 1.98), radius: 0.1, fill: c_dma.lighten(90%), stroke: 0.85pt + c_dma)
  box_role(draw, (rx + 0.18, 1.35), (rx + 1.55, 1.85), tiny[GEMM], role: c_comp, w: 0.7pt)
  line((rx + 1.55, 1.6), (rx + 2.22, 1.6), stroke: 0.9pt + c_dma, mark: arrow(c_dma))
  box_role(draw, (rx + 2.26, 1.35), (rx + 3.95, 1.85), tiny[片上就地 ReLU], role: c_mem, w: 0.7pt)
  line((rx + 4.15, 1.6), (rx + 5.15, 1.6), stroke: 0.9pt + c_dma, mark: arrow(c_dma))
  box_role(draw, (rx + 5.18, 1.35), (rx + 6.0, 1.85), tiny[HBM], role: c_inter, w: 0.7pt)

  content((rx + 3.0, 0.55), tiny[省去一次核函数启动与 32 KB 中间往返流量])
})
