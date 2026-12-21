// 智能计算软件栈五层统一架构与三大商用生态组件映射（专用留白分隔跨硬件移植分界线，零重叠）。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 顶层（硬件无关层）：y = 4.15..4.85
  box_role(draw, (0.0, 4.15), (4.65, 4.85), tiny[*框架与图引擎（→ 7.2 节）*], role: c_inter, w: 0.85pt)
  box_role(draw, (4.85, 4.15), (12.5, 4.85), tiny[PyTorch / JAX / MindSpore 统一张量、自动微分与算子分派], role: c_inter, w: 0.7pt)

  // 专用留白带放橙色虚线与标注（y = 3.78，绝不触碰上下任何边框）
  line((0.0, 3.78), (7.6, 3.78), stroke: (paint: c_ctrl, thickness: 1.0pt, dash: "dashed"))
  content((7.8, 3.78), anchor: "west", tiny(text(fill: c_ctrl)[*跨硬件移植分界线（此线以下各家互不兼容）*]))

  // 下方四层（硬件相关层）
  let layers = (
    (2.75, c_ctrl, [AI 编译器与核函数语言（→ 7.3/7.4）], [NVCC / PTX / Triton     |     XLA / Pallas     |     BiSheng / Ascend C / BANG C]),
    (1.85, c_comp, [高性能算子库与集合通信库],             [cuBLAS / cuDNN / NCCL   |   XLA Ops / ICI   |   CANN Ops / HCCL / CNNL]),
    (0.95, c_mem,  [设备运行时与任务流管理],               [CUDA Runtime            |   PJRT / TPU Runtime   |   AscendCL / CNRT]),
    (0.05, c_dma,  [底层驱动与硬件微架构（7.1.2—7.1.4）],  [NVIDIA GPU              |   Google TPU      |   华为昇腾 / 寒武纪 MLU]),
  )
  for (y, col, left, right) in layers {
    box_role(draw, (0.0, y), (4.65, y + 0.72), tiny[*#left*], role: col, w: 0.8pt)
    box_role(draw, (4.85, y), (12.5, y + 0.72), tiny(right), role: col, w: 0.65pt)
  }
})
