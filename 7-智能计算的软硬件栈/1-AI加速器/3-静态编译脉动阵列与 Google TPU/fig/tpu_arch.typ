// TPU v1 推理架构向 TPU v2/v4 训练架构的演进对照（统一角色色系）。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左半：TPU v1（推理专用）
  rect((0, 0.2), (5.6, 4.4), radius: 0.12, stroke: 0.9pt + ink, fill: luma(250))
  content((2.8, 4.12), small[*TPU v1（28 nm，推理专用）*])
  box_role(draw, (0.3, 3.25), (5.3, 3.8), tiny[粗粒度 5 指令控制（无缓存、无动态调度）], role: c_ctrl, w: 0.7pt)
  box_role(draw, (0.3, 2.35), (2.7, 3.05), tiny[24 MiB 统一缓冲], role: c_mem, w: 0.7pt)
  box_role(draw, (2.9, 2.35), (5.3, 3.05), tiny[4 MiB 32 位累加器], role: c_mem, w: 0.7pt)
  box_role(draw, (0.3, 1.35), (5.3, 2.15), tiny[*256×256 INT8 脉动阵列（92 TOPS）+ 固定激活管线*], role: c_comp, w: 0.9pt)
  box_role(draw, (0.3, 0.42), (5.3, 1.05), tiny[片外 DDR3（34 GB/s，平衡点 1350 MAC/B）], role: c_inter, dashed: true)

  // 中间箭头
  line((5.75, 2.3), (6.55, 2.3), stroke: 1.1pt + c_ctrl, mark: arrow(c_ctrl))
  content((6.15, 2.68), tiny[训推\ 演进])

  // 右半：TPU v4（训推一体）
  rect((6.7, 0.2), (12.4, 4.4), radius: 0.12, stroke: 0.9pt + c_comp, fill: luma(250))
  content((9.55, 4.12), small[*TPU v4（训推一体，双张量核）*])
  box_role(draw, (7.0, 3.25), (12.1, 3.8), tiny[XLA 静态编译排程 + 通用向量单元（VPU）主导], role: c_ctrl, w: 0.7pt)
  box_role(draw, (7.0, 2.35), (12.1, 3.05), tiny[统一向量片上存储 + 稀疏核心（嵌入表离散访存）], role: c_mem, w: 0.7pt)
  box_role(draw, (7.0, 1.35), (12.1, 2.15), tiny[*多块 128×128 BF16 MXU 协处理器（275 TFLOP/s）*], role: c_comp, w: 0.9pt)
  box_role(draw, (7.0, 0.42), (12.1, 1.05), tiny[32 GiB HBM（1200 GB/s，平衡点 229.2 FLOP/B）+ ICI 路由], role: c_inter, dashed: true)
})
