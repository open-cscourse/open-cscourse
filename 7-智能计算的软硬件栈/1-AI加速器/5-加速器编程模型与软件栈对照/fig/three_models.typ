// 三类主流加速器编程范式的可视化执行模型对照（CUDA 网格 / XLA-Pallas 块规格 / Ascend C-BANG C 三段流水）。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 栏 1：CUDA（网格 -> 块 -> 线程束）
  rect((0.0, 0.2), (3.95, 4.45), radius: 0.12, fill: c_comp.lighten(93%), stroke: 0.85pt + c_comp)
  content((1.98, 4.16), small[*CUDA（NVIDIA GPU）*])
  content((1.98, 3.8), tiny[硬件线程束切换 → 单线程视角])
  // 画 2x2 Grid of Blocks
  for r in range(2) {
    for c in range(2) {
      let x = 0.45 + c * 1.62
      let y = 2.68 - r * 0.78
      rect((x, y), (x + 1.42, y + 0.62), radius: 0.06, fill: white, stroke: 0.7pt + c_comp)
      for t in range(4) {
        rect((x + 0.1 + t * 0.31, y + 0.14), (x + 0.34 + t * 0.31, y + 0.48), fill: c_comp.lighten(45%), stroke: 0.35pt + c_comp)
      }
    }
  }
  box_role(draw, (0.35, 1.05), (3.6, 1.62), tiny[显式共享内存 + 块内屏障], role: c_mem, w: 0.7pt)
  content((1.98, 0.58), tiny[前沿核函数经 TMA 引入异步化])

  // 栏 2：XLA / Pallas（整图融合 + BlockSpec 切块）
  let x2 = 4.3
  rect((x2, 0.2), (x2 + 3.95, 4.45), radius: 0.12, fill: c_ctrl.lighten(93%), stroke: 0.85pt + c_ctrl)
  content((x2 + 1.98, 4.16), small[*XLA / Pallas（TPU）*])
  content((x2 + 1.98, 3.8), tiny[静态编译排程 → 整图与块视角])
  box_role(draw, (x2 + 0.35, 2.95), (x2 + 3.6, 3.5), tiny[高层数组图（JAX / XLA）], role: c_ctrl, w: 0.7pt)
  line((x2 + 1.98, 2.95), (x2 + 1.98, 2.6), stroke: 0.85pt + c_ctrl, mark: arrow(c_ctrl))
  box_role(draw, (x2 + 0.35, 1.95), (x2 + 3.6, 2.58), tiny[BlockSpec 切块（HBM ↔ VMEM）], role: c_dma, w: 0.7pt)
  line((x2 + 1.98, 1.95), (x2 + 1.98, 1.62), stroke: 0.85pt + c_comp, mark: arrow(c_comp))
  box_role(draw, (x2 + 0.35, 1.05), (x2 + 3.6, 1.6), tiny[MXU 脉动阵列静态执行], role: c_comp, w: 0.7pt)
  content((x2 + 1.98, 0.58), tiny[无需手管单条标量线程])

  // 栏 3：Ascend C / BANG C（CopyIn -> TQue -> Compute -> CopyOut）
  let x3 = 8.6
  rect((x3, 0.2), (x3 + 4.1, 4.45), radius: 0.12, fill: c_mem.lighten(93%), stroke: 0.85pt + c_mem)
  content((x3 + 2.05, 4.16), small[*Ascend C / BANG C*])
  content((x3 + 2.05, 3.8), tiny[显式多级缓冲 → 三段队列流水])
  box_role(draw, (x3 + 0.32, 2.95), (x3 + 3.78, 3.48), tiny[1. CopyIn（MTE / DMA 搬入）], role: c_dma, w: 0.7pt)
  line((x3 + 2.05, 2.95), (x3 + 2.05, 2.62), stroke: 0.85pt + c_ctrl, mark: arrow(c_ctrl))
  box_role(draw, (x3 + 0.32, 2.0), (x3 + 3.78, 2.6), tiny[2. Compute（L0 / NRAM 矩阵算）], role: c_comp, w: 0.7pt)
  line((x3 + 2.05, 2.0), (x3 + 2.05, 1.66), stroke: 0.85pt + c_ctrl, mark: arrow(c_ctrl))
  box_role(draw, (x3 + 0.32, 1.05), (x3 + 3.78, 1.64), tiny[3. CopyOut（UB / 队列写回）], role: c_inter, w: 0.7pt)
  content((x3 + 2.05, 0.58), tiny[软件显式声明地址空间与双缓冲])
})
