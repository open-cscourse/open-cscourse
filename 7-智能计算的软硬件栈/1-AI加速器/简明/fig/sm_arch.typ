// NVIDIA A100 流多处理器（SM）与芯片存储层次组织（规格取自 Ampere 架构白皮书）。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 外框：单个 SM（共 108 个）
  rect((0, 1.35), (12.0, 5.15), radius: 0.12, stroke: 1pt + ink, fill: luma(250))
  content((6.0, 4.9), small[*流多处理器 SM（A100 全卡启用 108 个，单 SM 64 线程束槽位 / 2048 线程）*])

  // 4 个处理块
  for i in range(4) {
    let x = 0.25 + i * 2.92
    rect((x, 2.3), (x + 2.72, 4.6), radius: 0.08, stroke: 0.6pt + c_inter, fill: white)
    box_role(draw, (x + 0.12, 4.05), (x + 2.6, 4.48), tiny[线程束调度器 + L0 指令缓存], role: c_ctrl, w: 0.7pt)
    box_role(draw, (x + 0.12, 3.48), (x + 2.6, 3.96), tiny[64 KB 寄存器堆（16384×32b）], role: c_mem, w: 0.7pt)
    box_role(draw, (x + 0.12, 2.94), (x + 2.6, 3.38), tiny[16 FP32 + 16 INT32 + 8 FP64], role: c_comp, w: 0.7pt)
    box_role(draw, (x + 0.12, 2.40), (x + 2.6, 2.84), tiny[*1 × Tensor Core（256 MAC/拍）*], role: c_comp, w: 0.9pt)
  }
  box_role(draw, (0.25, 1.52), (11.75, 2.12), small[192 KB 统一 L1 数据缓存与共享内存（最多可划出 164 KB 显式共享内存）], role: c_mem)

  // 下层：片上 L2 与片外 HBM2
  box_role(draw, (0.0, 0.55), (12.0, 1.15), small[40 MB 芯片共享 L2 缓存（所有 108 个 SM 共享，吸收跨线程块数据复用）], role: c_mem)
  box_role(draw, (0.0, -0.35), (12.0, 0.28), small[40 GB 片外 HBM2 高带宽显存（1555 GB/s，异步拷贝引擎直达共享内存）], role: c_inter, dashed: true)

  line((6.0, 1.52), (6.0, 1.15), stroke: 1.0pt + c_dma, mark: arrow(c_dma))
  line((6.0, 0.55), (6.0, 0.28), stroke: 1.0pt + c_dma, mark: arrow(c_dma))
})
