// TPU v1 推理专用架构向 TPU v4 训推一体架构的演进对照（充足留白，零文字出框）。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左半：TPU v1（推理专用）
  rect((0.0, 0.2), (5.8, 4.55), radius: 0.12, stroke: 0.9pt + ink, fill: luma(251))
  content((2.9, 4.26), small[*TPU v1（28 nm，推理专用）*])
  box_role(draw, (0.28, 3.36), (5.52, 3.92), tiny[5 条粗粒度指令控制（无缓存、无动态调度）], role: c_ctrl, w: 0.75pt)
  box_role(draw, (0.28, 2.44), (2.82, 3.16), tiny[24 MiB 统一缓冲], role: c_mem, w: 0.75pt)
  box_role(draw, (2.98, 2.44), (5.52, 3.16), tiny[4 MiB 32 位累加器], role: c_mem, w: 0.75pt)
  box_role(draw, (0.28, 1.42), (5.52, 2.24), align(center)[#tiny[*256×256 INT8 脉动阵列（92 TOPS）*] \ #tiny[硬连线固定激活与池化管线]], role: c_comp, w: 0.9pt)
  box_role(draw, (0.28, 0.42), (5.52, 1.16), align(center)[#tiny[片外 DDR3（34 GB/s）] \ #tiny[平衡点 1350 MAC/B（严重受带宽限制）]], role: c_inter, dashed: true)

  // 中间演进箭头
  line((5.95, 2.38), (6.75, 2.38), stroke: 1.15pt + c_ctrl, mark: arrow(c_ctrl))
  content((6.35, 2.82), tiny[训推\ 演进])

  // 右半：TPU v4（训推一体）
  rect((6.9, 0.2), (12.8, 4.55), radius: 0.12, stroke: 0.9pt + c_comp, fill: luma(251))
  content((9.85, 4.26), small[*TPU v4（训推一体，双张量核）*])
  box_role(draw, (7.18, 3.36), (12.52, 3.92), tiny[XLA 静态排程 + 通用向量单元（VPU）主导], role: c_ctrl, w: 0.75pt)
  box_role(draw, (7.18, 2.44), (12.52, 3.16), tiny[统一向量片上存储 + 稀疏核心（嵌入表离散查表）], role: c_mem, w: 0.75pt)
  box_role(draw, (7.18, 1.42), (12.52, 2.24), align(center)[#tiny[*多块 128×128 BF16 MXU 协处理器*] \ #tiny[单片峰值 275 TFLOP/s，支持混合精度训练]], role: c_comp, w: 0.9pt)
  box_role(draw, (7.18, 0.42), (12.52, 1.16), align(center)[#tiny[32 GiB HBM（1200 GB/s）+ 片上 ICI 路由器] \ #tiny[平衡点 229.2 FLOP/B（左移 11.8 倍）]], role: c_inter, dashed: true)
})
