#import "@preview/cetz:0.5.3"

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let accent_soft = rgb("#E6F4F6")
#let panel = rgb("#F5F7F9")
#let border = rgb("#CBD5E1")
#let muted = rgb("#52606D")

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  // Column headers
  content((1.30, 5.42), text(weight: "bold")[引擎])
  content((5.55, 5.42), text(weight: "bold")[键值管理与调度])
  content((10.55, 5.42), text(weight: "bold")[核函数与解码])
  content((14.65, 5.42), text(weight: "bold")[硬件与生产定位])
  line((0.2, 5.12), (16.6, 5.12), stroke: 0.9pt + ink)

  // Row 1: vLLM
  rect((0.2, 3.65), (2.4, 4.88), radius: 3pt, fill: accent_soft, stroke: 0.95pt + accent)
  content((1.30, 4.26), text(weight: "bold", fill: accent)[vLLM])

  rect((2.70, 3.65), (8.40, 4.88), radius: 3pt, fill: panel, stroke: 0.85pt + border)
  content((5.55, 4.46), text(size: 7.9pt)[哈希分页块池 + 零开销调度])
  content((5.55, 3.98), text(size: 7.4pt, fill: muted)[GPU 原生准备输入免同步])

  rect((8.70, 3.65), (12.40, 4.88), radius: 3pt, fill: panel, stroke: 0.85pt + border)
  content((10.55, 4.46), text(size: 7.9pt)[`AttentionBackend`])
  content((10.55, 3.98), text(size: 7.4pt, fill: muted)[`torch.compile` 局部融合])

  rect((12.70, 3.65), (16.6, 4.88), radius: 3pt, fill: white, stroke: 0.85pt + accent)
  content((14.65, 4.46), text(size: 7.9pt)[树外插件 `OpManager`])
  content((14.65, 3.98), text(size: 7.4pt, fill: muted)[模型与多芯片覆盖最广])

  // Row 2: SGLang
  rect((0.2, 2.05), (2.4, 3.28), radius: 3pt, fill: accent_soft, stroke: 0.95pt + accent)
  content((1.30, 2.66), text(weight: "bold", fill: accent)[SGLang])

  rect((2.70, 2.05), (8.40, 3.28), radius: 3pt, fill: panel, stroke: 0.85pt + border)
  content((5.55, 2.86), text(size: 7.9pt)[RadixAttention 基数树复用])
  content((5.55, 2.38), text(size: 7.4pt, fill: muted)[HiCache 分层与原生分离])

  rect((8.70, 2.05), (12.40, 3.28), radius: 3pt, fill: panel, stroke: 0.85pt + border)
  content((10.55, 2.86), text(size: 7.9pt)[压缩状态机跳转解码])
  content((10.55, 2.38), text(size: 7.4pt, fill: muted)[单步直出确定性 JSON])

  rect((12.70, 2.05), (16.6, 3.28), radius: 3pt, fill: white, stroke: 0.85pt + accent)
  content((14.65, 2.86), text(size: 7.9pt)[智能体多轮与专家并行])
  content((14.65, 2.38), text(size: 7.4pt, fill: muted)[自带网关, 运维面较大])

  // Row 3: TensorRT-LLM
  rect((0.2, 0.45), (2.4, 1.68), radius: 3pt, fill: panel, stroke: 0.95pt + ink)
  content((1.30, 1.06), text(weight: "bold")[TRT-LLM])

  rect((2.70, 0.45), (8.40, 1.68), radius: 3pt, fill: panel, stroke: 0.85pt + border)
  content((5.55, 1.26), text(size: 7.9pt)[飞行批处理 + 重叠调度])
  content((5.55, 0.78), text(size: 7.4pt, fill: muted)[PyTorch 后端统一部署])

  rect((8.70, 0.45), (12.40, 1.68), radius: 3pt, fill: panel, stroke: 0.85pt + border)
  content((10.55, 1.26), text(size: 7.9pt)[FP8 / NVFP4 专用核])
  content((10.55, 0.78), text(size: 7.4pt, fill: muted)[CUDA 回调流捕获语法])

  rect((12.70, 0.45), (16.6, 1.68), radius: 3pt, fill: white, stroke: 0.85pt + ink)
  content((14.65, 1.26), text(size: 7.9pt)[NVIDIA 平台峰值性能])
  content((14.65, 0.78), text(size: 7.4pt, fill: bad)[须核查特性组合矩阵])
})
