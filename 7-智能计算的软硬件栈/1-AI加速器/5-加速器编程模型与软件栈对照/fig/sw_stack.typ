// 智能计算软件栈五层统一架构与三大商用生态组件映射（向上衔接 7.2 深度学习框架）。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let layers = (
    (3.6, c_inter, [框架与图引擎（→ 7.2 节）], [PyTorch / JAX / MindSpore 统一张量与算子分派]),
    (2.7, c_ctrl,  [AI 编译器与核函数语言（→ 7.3/7.4）], [NVCC/PTX/Triton   |   XLA/Pallas   |   BiSheng/Ascend C/BANG C]),
    (1.8, c_comp,  [高性能算子库与集合通信库], [cuBLAS/cuDNN/NCCL   |   XLA Ops/ICI   |   CANN Ops/HCCL / CNNL]),
    (0.9, c_mem,   [设备运行时与任务流管理], [CUDA Runtime   |   PJRT / TPU Runtime   |   AscendCL / CNRT]),
    (0.0, c_dma,   [底层驱动与硬件微架构（7.1.2—7.1.4）], [NVIDIA GPU   |   Google TPU   |   华为昇腾 / 寒武纪 MLU]),
  )
  for (y, col, left, right) in layers {
    box_role(draw, (0.0, y), (4.6, y + 0.72), tiny[*#left*], role: col, w: 0.8pt)
    box_role(draw, (4.8, y), (12.4, y + 0.72), tiny(right), role: col, w: 0.6pt)
  }
  line((0.0, 3.49), (12.4, 3.49), stroke: (paint: c_ctrl, thickness: 1.0pt, dash: "dashed"))
  content((12.35, 3.49), anchor: "south-east", tiny(text(fill: c_ctrl)[跨硬件移植分界线（此线以下各家互不兼容）]))
})
