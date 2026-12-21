// 寒武纪 MLU 核簇分层结构（左）与机架铜背板 NVL72 vs 跨机柜光互连 CloudMatrix 超节点（右）。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左侧：寒武纪 MLU 处理器簇（4 个 MLU 核 + 共享 SRAM + 专用存储核）
  rect((0.0, 0.2), (6.3, 4.4), radius: 0.12, fill: luma(251), stroke: 0.85pt + c_mem)
  content((3.15, 4.12), small[*寒武纪 MLU 处理器簇（同类显式 NPU）*])
  for i in range(4) {
    let x = 0.2 + i * 1.5
    box_role(draw, (x, 2.42), (x + 1.4, 3.78), align(center)[#tiny[*MLU 核 #i*] \ #tiny[ALU/VFU/TFU] \ #tiny[2×DMA 队列] \ #tiny[NRAM/WRAM]], role: c_comp, w: 0.7pt)
    line((x + 0.7, 2.42), (x + 0.7, 2.0), stroke: 0.75pt + c_dma, mark: (start: "<", end: ">", fill: c_dma, scale: 0.45))
  }
  box_role(draw, (0.2, 1.3), (4.3, 1.98), tiny[*簇内共享便笺 SRAM*（吸收多核复用）], role: c_mem, w: 0.75pt)
  box_role(draw, (4.48, 1.3), (6.1, 1.98), tiny[*专用存储核*\ （专司搬运）], role: c_dma, w: 0.75pt)
  box_role(draw, (0.2, 0.42), (6.1, 1.05), tiny[多簇组成整芯片，共享片外高带宽显存], role: c_inter, dashed: true)

  // 右侧：铜背板 vs 全光超节点物理边界对比
  let rx = 6.75
  content((rx + 2.95, 4.12), small[*机架级超节点的铜光物理介质取舍*])
  // 上：NVL72 单机架铜背板
  rect((rx, 2.35), (rx + 5.9, 3.75), radius: 0.1, fill: c_comp.lighten(92%), stroke: 0.8pt + c_comp)
  content((rx + 2.95, 3.48), tiny[*NVIDIA NVL72（单机架内 72 颗 GPU）*])
  rect((rx + 0.35, 2.55), (rx + 1.55, 3.22), radius: 0.06, fill: c_comp.lighten(60%), stroke: 0.7pt + c_comp)
  content((rx + 0.95, 2.88), tiny[单机架])
  content((rx + 3.75, 2.88), align(center)[#tiny[物理距离短，高速铜背板全互连] \ #tiny[信号完整性与功耗成本最优]])

  // 下：CloudMatrix 跨十余机柜光互连
  rect((rx, 0.42), (rx + 5.9, 2.05), radius: 0.1, fill: c_ctrl.lighten(92%), stroke: 0.8pt + c_ctrl)
  content((rx + 2.95, 1.78), tiny[*华为 CloudMatrix（跨十余机柜数百颗昇腾）*])
  for k in range(3) {
    let x = rx + 0.35 + k * 0.7
    rect((x, 0.65), (x + 0.55, 1.48), radius: 0.05, fill: c_ctrl.lighten(55%), stroke: 0.65pt + c_ctrl)
    content((x + 0.28, 1.06), tiny[柜#k])
    if k < 2 {
      line((x + 0.55, 1.06), (x + 0.7, 1.06), stroke: 1.0pt + c_dma)
    }
  }
  content((rx + 4.15, 1.06), align(center)[#tiny[超出铜缆传输极限，全面改用光互连] \ #tiny[换取更大单域张量与专家并行规模]])
})
