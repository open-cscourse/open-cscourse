// SIMT 分支发散的 32 通道活跃掩码执行对照（束间分化 vs 束内奇偶通道分化，code/gpu_sim.c）。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 上半部：束间分化（整束同路，100% 满载，768 拍）
  content((0.0, 3.85), anchor: "west", small[*情形一：束间条件分化（同一线程束 32 通道同路，总耗时 768 拍，SIMD 利用率 100.0%）*])
  // Warp 0 全走快路径 + 汇合；Warp 1 全走慢路径 + 汇合
  content((1.1, 3.22), anchor: "east", tiny[Warp 0])
  for i in range(8) {
    rect((1.3 + i * 0.22, 3.0), (1.3 + i * 0.22 + 0.18, 3.44), fill: c_comp.lighten(25%), stroke: 0.4pt + c_comp)
  }
  content((3.15, 3.22), anchor: "west", tiny[快路径 4 拍（32 通道全活）])
  rect((6.8, 3.0), (8.2, 3.44), radius: 0.06, fill: c_dma.lighten(60%), stroke: 0.65pt + c_dma)
  content((7.5, 3.22), tiny[汇合尾 4 拍])

  content((1.1, 2.58), anchor: "east", tiny[Warp 1])
  for i in range(8) {
    rect((1.3 + i * 0.22, 2.36), (1.3 + i * 0.22 + 0.18, 2.8), fill: c_mem.lighten(25%), stroke: 0.4pt + c_mem)
  }
  content((3.15, 2.58), anchor: "west", tiny[慢路径 12 拍（32 通道全活）])
  rect((6.8, 2.36), (8.2, 2.8), radius: 0.06, fill: c_dma.lighten(60%), stroke: 0.65pt + c_dma)
  content((7.5, 2.58), tiny[汇合尾 4 拍])

  // 分隔线
  line((0.0, 2.02), (12.2, 2.02), stroke: (paint: luma(195), thickness: 0.7pt, dash: "dashed"))

  // 下半部：束内奇偶通道分化（两分支串行，1280 拍，60% 利用率）
  content((0.0, 1.68), anchor: "west", small[*情形二：束内通道分化（每束 16 对 16 串行执行两路径，总耗时 1280 拍，利用率跌至 60.0%）*])
  content((1.1, 1.02), anchor: "east", tiny[每条 Warp])
  // 阶段 1：仅偶通道活跃（4 拍）
  for i in range(8) {
    let act = calc.rem(i, 2) == 0
    rect((1.3 + i * 0.22, 0.78), (1.3 + i * 0.22 + 0.18, 1.24),
      fill: if act { c_comp.lighten(25%) } else { luma(235) }, stroke: 0.4pt + if act { c_comp } else { luma(175) })
  }
  content((2.18, 0.52), tiny[快路径 4 拍（半数掩蔽）])
  line((3.15, 1.01), (3.65, 1.01), stroke: 0.8pt + c_ctrl, mark: arrow(c_ctrl))
  // 阶段 2：仅奇通道活跃（12 拍）
  for i in range(8) {
    let act = calc.rem(i, 2) == 1
    rect((3.8 + i * 0.35, 0.78), (3.8 + i * 0.35 + 0.28, 1.24),
      fill: if act { c_ctrl.lighten(30%) } else { luma(235) }, stroke: 0.4pt + if act { c_ctrl } else { luma(175) })
  }
  content((5.2, 0.52), tiny[慢路径 12 拍（半数掩蔽）])
  line((6.7, 1.01), (7.2, 1.01), stroke: 0.8pt + c_ctrl, mark: arrow(c_ctrl))
  // 阶段 3：重新汇合（4 拍）
  for i in range(8) {
    rect((7.35 + i * 0.22, 0.78), (7.35 + i * 0.22 + 0.18, 1.24), fill: c_dma.lighten(45%), stroke: 0.4pt + c_dma)
  }
  content((8.23, 0.52), tiny[汇合尾 4 拍（全活）])
  content((9.45, 1.01), anchor: "west", tiny(text(fill: c_ctrl)[*耗时增加 66.7%*]))
})
