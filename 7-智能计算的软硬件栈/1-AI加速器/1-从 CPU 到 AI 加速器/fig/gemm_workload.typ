// 统一 LLM 线性投影层 Y = X W (K=N=4096, BF16) 的两种极端运行态几何示意：Decode (M=1) vs Prefill (M=2048)。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左侧：Decode (M=1)
  content((2.85, 4.35), small[*自回归解码态（Decode，M = 1）*])
  // X: 1 x 4096 (细长条)
  rect((0.2, 2.35), (2.2, 2.62), radius: 0.04, fill: c_mem.lighten(70%), stroke: 0.9pt + c_mem)
  content((1.2, 2.86), tiny[$X$（1 × 4096）])
  content((2.48, 2.48), small[$times$])
  // W: 4096 x 4096 (大正方形)
  rect((2.75, 1.45), (4.85, 3.55), radius: 0.06, fill: c_comp.lighten(82%), stroke: 0.9pt + c_comp)
  content((3.8, 2.5), align(center)[#small[*$W$*] \ #tiny[4096 × 4096] \ #tiny[32 MiB 权重]])
  content((5.15, 2.48), small[$=$])
  // Y: 1 x 4096
  rect((5.42, 2.35), (5.72, 2.62), radius: 0.04, fill: c_ctrl.lighten(70%), stroke: 0.9pt + c_ctrl)
  content((5.57, 2.86), tiny[$Y$])
  // 结论条
  rect((0.2, 0.3), (5.72, 1.1), radius: 0.08, fill: c_ctrl.lighten(90%), stroke: 0.7pt + c_ctrl)
  content((2.96, 0.7), align(center)[#tiny[搬入 32 MiB 权重，每个权重仅做 1 次乘加] \ #tiny[*$I_"max" = 1.00$ FLOP/B（极端带宽受限）*]])

  // 中间分隔虚线
  line((6.25, 0.2), (6.25, 4.45), stroke: (paint: luma(195), thickness: 0.7pt, dash: "dashed"))

  // 右侧：Prefill (M=2048)
  let rx = 6.75
  content((rx + 2.85, 4.35), small[*预填充与批量训练态（Prefill，M = 2048）*])
  // X: 2048 x 4096 (厚块)
  rect((rx, 1.95), (rx + 2.0, 3.05), radius: 0.06, fill: c_mem.lighten(75%), stroke: 0.9pt + c_mem)
  content((rx + 1.0, 2.5), align(center)[#small[*$X$*] \ #tiny[2048 × 4096] \ #tiny[16 MiB]])
  content((rx + 2.28, 2.5), small[$times$])
  // W: 4096 x 4096
  rect((rx + 2.55, 1.45), (rx + 4.65, 3.55), radius: 0.06, fill: c_comp.lighten(82%), stroke: 0.9pt + c_comp)
  content((rx + 3.6, 2.5), align(center)[#small[*$W$*] \ #tiny[4096 × 4096] \ #tiny[32 MiB 权重]])
  content((rx + 4.92, 2.5), small[$=$])
  // Y: 2048 x 4096
  rect((rx + 5.18, 1.95), (rx + 6.08, 3.05), radius: 0.06, fill: c_dma.lighten(78%), stroke: 0.9pt + c_dma)
  content((rx + 5.63, 2.5), align(center)[#small[*$Y$*] \ #tiny[16 MiB]])
  // 结论条
  rect((rx, 0.3), (rx + 6.08, 1.1), radius: 0.08, fill: c_comp.lighten(90%), stroke: 0.7pt + c_comp)
  content((rx + 3.04, 0.7), align(center)[#tiny[同一份 32 MiB 权重被 2048 个词元反复复用] \ #tiny[*$I_"max" = 1024$ FLOP/B（计算受限潜力）*]])
})
