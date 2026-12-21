// NVIDIA A100 整片组织（上）与单个流多处理器 SM 四分区微架构（下），规格取自 Ampere 架构白皮书。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 上半部：GA100 整片（8 GPC × 8 TPC）+ L2 + HBM2
  content((0.0, 5.95), anchor: "west", small[*A100 芯片整片组织（GA100 含 128 SM，量产启用 108 个）*])
  for g in range(8) {
    let gx = g * 0.72
    rect((gx, 4.45), (gx + 0.64, 5.65), radius: 0.04, fill: c_comp.lighten(86%), stroke: 0.55pt + c_comp)
    for t in range(8) {
      rect((gx + 0.05, 4.5 + t * 0.14), (gx + 0.59, 4.5 + t * 0.14 + 0.1), fill: white, stroke: 0.3pt + luma(160))
    }
  }
  box_role(draw, (6.05, 5.12), (12.4, 5.65), tiny[*40 MB 芯片共享 L2 缓存*（吸收跨 SM 分块复用）], role: c_mem, w: 0.75pt)
  box_role(draw, (6.05, 4.45), (12.4, 4.98), tiny[*40 GB HBM2 显存*（1555 GB/s，异步拷贝直达共享内存）], role: c_inter, w: 0.75pt, dashed: true)
  line((5.78, 5.38), (6.05, 5.38), stroke: 0.8pt + c_dma, mark: arrow(c_dma))
  line((5.78, 4.72), (6.05, 4.72), stroke: 0.8pt + c_dma, mark: arrow(c_dma))

  // 放大虚线连接至单个 SM
  line((0.32, 4.45), (0.0, 3.85), stroke: (paint: luma(160), thickness: 0.6pt, dash: "dashed"))
  line((5.4, 4.45), (12.4, 3.85), stroke: (paint: luma(160), thickness: 0.6pt, dash: "dashed"))

  // 下半部：单个 SM（四个宽敞的处理块，无任何文字出框）
  rect((0.0, 0.2), (12.4, 3.85), radius: 0.12, fill: luma(251), stroke: 0.95pt + ink)
  content((6.2, 3.58), small[*单个流多处理器 SM（64 线程束槽位 / 2048 线程 / 65536 个 32 位寄存器）*])
  for i in range(4) {
    let x = 0.25 + i * 3.02
    rect((x, 1.15), (x + 2.84, 3.3), radius: 0.08, fill: white, stroke: 0.65pt + c_inter)
    box_role(draw, (x + 0.1, 2.74), (x + 2.74, 3.18), tiny[线程束调度 + L0 指令], role: c_ctrl, w: 0.65pt)
    box_role(draw, (x + 0.1, 2.22), (x + 2.74, 2.66), tiny[64 KB 寄存器堆], role: c_mem, w: 0.65pt)
    box_role(draw, (x + 0.1, 1.72), (x + 2.74, 2.14), tiny[16 FP32 + 16 INT32], role: c_comp, w: 0.65pt)
    box_role(draw, (x + 0.1, 1.24), (x + 2.74, 1.64), tiny[*1 × Tensor Core*], role: c_comp, w: 0.85pt)
  }
  box_role(draw, (0.25, 0.38), (12.15, 0.96), small[192 KB 统一 L1 数据缓存与共享内存（最多划出 164 KB 显式共享内存）], role: c_mem, w: 0.8pt)
})
