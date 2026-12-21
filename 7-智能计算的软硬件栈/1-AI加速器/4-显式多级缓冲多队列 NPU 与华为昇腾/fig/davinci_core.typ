// 达芬奇 AI Core 内部数据通路（左）与昇腾 910A/910B 矩向核解耦演进的核阵列对比（右）。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左侧：达芬奇 AI Core 真实数据通路
  rect((0.0, 0.2), (7.55, 4.95), radius: 0.12, stroke: 0.9pt + ink, fill: luma(251))
  content((3.78, 4.66), small[*达芬奇 AI Core 数据通路（昇腾 910，Hot Chips 31）*])
  box_role(draw, (0.3, 3.85), (7.25, 4.4), tiny[*标量控制单元 + 事件同步模块*（顺序派发 Cube / Vector / MTE 队列）], role: c_ctrl, w: 0.8pt)
  box_role(draw, (0.3, 2.66), (2.45, 3.58), align(center)[#tiny[*3D Cube*] \ #tiny[16×16×16\ 4096 MAC/拍]], role: c_comp, w: 0.9pt)
  box_role(draw, (2.7, 2.66), (4.85, 3.58), align(center)[#tiny[*向量单元*] \ #tiny[激活、归约\ 与格式转换]], role: c_comp, w: 0.8pt)
  box_role(draw, (5.1, 2.66), (7.25, 3.58), align(center)[#tiny[*MTE 引擎*] \ #tiny[随路转置、\ 补零与重排]], role: c_dma, w: 0.8pt)
  // 控制派发箭头
  for cx in (1.38, 3.78, 6.18) {
    line((cx, 3.85), (cx, 3.58), stroke: 0.75pt + c_ctrl, mark: arrow(c_ctrl))
  }
  // L0 与 UB 存储及数据流箭头
  box_role(draw, (0.3, 1.62), (2.45, 2.38), align(center)[#tiny[*L0A / L0B*] \ #tiny[4096b 直供 Cube]], role: c_mem, w: 0.75pt)
  box_role(draw, (2.7, 1.62), (4.85, 2.38), align(center)[#tiny[*L0C（256 KB）*] \ #tiny[FP32 累加缓冲]], role: c_mem, w: 0.75pt)
  box_role(draw, (5.1, 1.62), (7.25, 2.38), align(center)[#tiny[*UB（256 KB）*] \ #tiny[向量与唯一出核]], role: c_mem, w: 0.75pt)
  line((1.38, 2.38), (1.38, 2.75), stroke: 0.8pt + c_mem, mark: arrow(c_mem))
  line((2.45, 3.0), (2.7, 2.2), stroke: 0.8pt + c_comp, mark: arrow(c_comp))
  line((4.85, 2.0), (5.1, 2.0), stroke: 0.8pt + c_dma, mark: arrow(c_dma))
  line((3.78, 2.38), (3.78, 2.75), stroke: 0.75pt + c_mem, mark: (start: "<", end: ">", fill: c_mem, scale: 0.5))

  box_role(draw, (0.3, 0.45), (7.25, 1.18), tiny[*L1 缓冲*（核内复用，8192b→L0A / 2048b→L0B）← 32 MB L2 ← HBM], role: c_mem, dashed: true)
  line((1.38, 1.18), (1.38, 1.62), stroke: 0.85pt + c_dma, mark: arrow(c_dma))
  line((6.18, 1.62), (6.18, 1.18), stroke: 0.85pt + c_dma, mark: arrow(c_dma))

  // 右侧：910A 耦合 32 核 vs 910B 分离 20+40 核直观小方格阵列
  let rx = 8.05
  content((rx + 2.25, 4.66), small[*910A → 910B 矩向核解耦*])
  rect((rx, 2.68), (rx + 4.5, 4.35), radius: 0.1, fill: c_mem.lighten(92%), stroke: 0.75pt + c_mem)
  content((rx + 2.25, 4.1), tiny[*910A：32 耦合核（配比 128 : 1）*])
  for r in range(2) {
    for c in range(8) {
      rect((rx + 0.32 + c * 0.48, 3.45 - r * 0.34), (rx + 0.72 + c * 0.48, 3.71 - r * 0.34),
        fill: c_comp.lighten(40%), stroke: 0.4pt + c_comp)
    }
  }
  content((rx + 2.25, 2.88), tiny[Cube 256 vs Vec 2 TFLOP/s])

  line((rx + 2.25, 2.68), (rx + 2.25, 2.22), stroke: 1.0pt + c_ctrl, mark: arrow(c_ctrl))

  rect((rx, 0.45), (rx + 4.5, 2.2), radius: 0.1, fill: c_comp.lighten(92%), stroke: 0.8pt + c_comp)
  content((rx + 2.25, 1.96), tiny[*910B：20 矩阵核 + 40 向量核（32 : 1）*])
  for c in range(5) {
    rect((rx + 0.3 + c * 0.4, 1.38), (rx + 0.62 + c * 0.4, 1.7), fill: c_comp.lighten(25%), stroke: 0.45pt + c_comp)
  }
  content((rx + 1.25, 1.12), tiny[20 矩阵核])
  for r in range(2) {
    for c in range(5) {
      rect((rx + 2.45 + c * 0.36, 1.48 - r * 0.28), (rx + 2.73 + c * 0.36, 1.7 - r * 0.28),
        fill: c_ctrl.lighten(35%), stroke: 0.4pt + c_ctrl)
    }
  }
  content((rx + 3.35, 1.02), tiny[40 向量核])
  content((rx + 2.25, 0.66), tiny[Cube 294.9 vs Vec 9.2 TFLOP/s（向量强 4×）])
})
