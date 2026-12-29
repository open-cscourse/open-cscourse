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

  // Left: Client & HTTP/SSE Gateway
  rect((0.0, 3.20), (3.25, 5.15), radius: 4pt, fill: panel, stroke: 0.9pt + ink)
  content((1.62, 4.62), text(weight: "bold")[HTTP / SSE 网关])
  content((1.62, 4.02), text(size: 6.6pt, fill: muted)[`/v1/chat/completions`])
  content((1.62, 3.55), text(size: 6.9pt, fill: accent)[`data: delta.content`])

  rect((0.0, 0.70), (3.25, 2.55), radius: 4pt, fill: panel, stroke: 0.9pt + border)
  content((1.62, 1.98), text(weight: "bold")[渲染器与分词])
  content((1.62, 1.28), text(size: 7.4pt, fill: muted)[对话模板与词元 ID])

  line((1.62, 3.20), (1.62, 2.55), mark: (end: ">"), stroke: 0.9pt + ink)

  // Center: Centralized Engine Core
  rect((4.35, 0.45), (8.90, 5.40), radius: 5pt, fill: accent_soft, stroke: 1.1pt + accent)
  content((6.62, 5.00), text(size: 8.0pt, weight: "bold", fill: accent)[集中式引擎核心 (CPU)])

  rect((4.62, 2.98), (8.62, 4.56), radius: 4pt, fill: white, stroke: 0.85pt + accent)
  content((6.62, 4.10), text(weight: "bold")[连续批处理调度器])
  content((6.62, 3.45), text(size: 7.3pt, fill: muted)[预算准入与分块预填充])

  rect((4.62, 0.82), (8.62, 2.48), radius: 4pt, fill: white, stroke: 0.85pt + accent)
  content((6.62, 2.00), text(weight: "bold")[分页块表分配器])
  content((6.62, 1.32), text(size: 7.3pt, fill: muted)[前缀复用与物理页映射])

  line((3.25, 1.62), (4.62, 3.65), mark: (end: ">"), stroke: 0.9pt + ink)
  line((6.62, 2.98), (6.62, 2.48), mark: (end: ">", start: ">"), stroke: 0.8pt + accent)

  // Broadcast & token return arrows
  line((8.90, 3.85), (11.05, 3.85), mark: (end: ">"), stroke: 1.0pt + accent)
  content((9.98, 4.28), text(size: 7.0pt, fill: accent)[IPC 广播])

  line((11.05, 1.55), (8.90, 1.55), mark: (end: ">"), stroke: 1.0pt + ink)
  content((9.98, 1.10), text(size: 7.0pt, fill: muted)[采样词元])

  // Return stream from engine core to SSE gateway
  line((4.35, 4.30), (3.25, 4.30), mark: (end: ">"), stroke: 0.95pt + accent)
  content((3.80, 4.72), text(size: 6.9pt, fill: accent)[增量流])

  // Right: Multi-GPU SPMD Workers
  rect((11.05, 0.45), (16.10, 5.40), radius: 5pt, fill: panel, stroke: 1.0pt + ink)
  content((13.58, 5.00), text(weight: "bold")[多卡 SPMD 工作进程组])

  rect((11.32, 3.42), (15.82, 4.56), radius: 3pt, fill: white, stroke: 0.85pt + ink)
  content((13.58, 4.15), text(weight: "bold")[GPU 0 工作进程])
  content((13.58, 3.68), text(size: 6.9pt, fill: muted)[权重分片 | 页式 KV 池 | 采样])

  rect((11.32, 2.00), (15.82, 3.06), radius: 3pt, fill: white, stroke: 0.85pt + border)
  content((13.58, 2.66), text(weight: "bold")[GPU 1 工作进程])
  content((13.58, 2.22), text(size: 6.9pt, fill: muted)[权重分片 | 页式 KV 池 | CUDA 图])

  rect((11.32, 0.72), (15.82, 1.64), radius: 3pt, fill: white, stroke: 0.85pt + border)
  content((13.58, 1.18), text(size: 7.3pt, fill: muted)[GPU 2..N 张量并行全规约同步])

  line((13.58, 3.42), (13.58, 3.06), stroke: (paint: accent, thickness: 0.9pt, dash: "dashed"))
  line((13.58, 2.00), (13.58, 1.64), stroke: (paint: accent, thickness: 0.9pt, dash: "dashed"))
})
