#import "@preview/cetz:0.5.3"

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let soft = rgb("#E6F4F7")
#let muted = rgb("#64748B")

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  // Client protocols
  rect((0.0, 2.35), (3.4, 5.15), radius: 4pt, fill: rgb("#F8FAFC"), stroke: 0.8pt + ink)
  content((1.7, 4.55), text(weight: "bold")[客户端请求])
  content((1.7, 3.8), text(size: 7.4pt, fill: muted)[HTTP / gRPC])
  content((1.7, 3.1), text(size: 7.4pt, fill: accent)[同机共享内存 IPC])

  line((3.4, 3.75), (4.4, 3.75), stroke: 0.9pt + ink, mark: (end: ">"))

  // Gateway + Canary Router
  rect((4.4, 2.1), (8.3, 5.4), radius: 4pt, fill: rgb("#FEF3C7"), stroke: 0.9pt + rgb("#D97706"))
  content((6.35, 4.75), text(weight: "bold")[服务网关与路由])
  content((6.35, 4.05), text(size: 7.4pt)[用户 ID 一致性哈希])
  content((6.35, 3.4), text(size: 7.4pt)[队列账龄准入限流])
  content((6.35, 2.7), text(size: 7.4pt, fill: muted)[按队列深度弹性扩缩])

  // Branch 1: 95% Stable v1 DAG Ensemble
  line((8.3, 4.5), (10.3, 5.4), stroke: 1.0pt + accent, mark: (end: ">"))
  content((9.15, 5.35), text(size: 7.4pt, weight: "bold", fill: accent)[95% 流量])

  rect((10.3, 4.35), (17.1, 6.45), radius: 4pt, fill: soft, stroke: 0.9pt + accent)
  content((13.7, 5.95), text(weight: "bold", fill: accent)[稳定版 v1：显存内多模型 DAG 编排])
  rect((10.7, 4.65), (12.5, 5.45), radius: 2pt, fill: white, stroke: 0.7pt + accent)
  content((11.6, 5.05), text(size: 7.4pt)[检测模型])
  line((12.5, 5.05), (13.0, 5.05), stroke: 0.8pt + accent, mark: (end: ">"))
  rect((13.0, 4.65), (14.7, 5.45), radius: 2pt, fill: white, stroke: 0.7pt + accent)
  content((13.85, 5.05), text(size: 7.4pt)[对齐校正])
  line((14.7, 5.05), (15.2, 5.05), stroke: 0.8pt + accent, mark: (end: ">"))
  rect((15.2, 4.65), (16.75, 5.45), radius: 2pt, fill: white, stroke: 0.7pt + accent)
  content((15.97, 5.05), text(size: 7.4pt)[特征识别])

  // Branch 2: 5% Canary v2 with Warmup + Readiness
  line((8.3, 3.0), (10.3, 2.35), stroke: 0.9pt + bad, mark: (end: ">"))
  content((9.15, 2.2), text(size: 7.4pt, weight: "bold", fill: bad)[5% 金丝雀])

  rect((10.3, 1.35), (17.1, 3.45), radius: 4pt, fill: rgb("#FFF5F5"), stroke: 0.9pt + bad)
  content((13.7, 2.95), text(weight: "bold", fill: bad)[灰度版 v2：热身预推理 + 就绪探针放行])
  content((13.7, 2.02), text(size: 7.3pt)[加载权重 -> Warmup 预热 -> Readiness 放行])

  // Bottom monitoring & rollback feedback
  rect((4.4, 0.0), (17.1, 0.9), radius: 3pt, fill: rgb("#F8FAFC"), stroke: 0.7pt + rgb("#CBD5E1"))
  content((10.75, 0.45), text(size: 7.5pt)[Prometheus 拉取 P99 / 错误率 / 分布漂移 -> 异常则原子切回 v1 无中断回滚])
  line((13.7, 1.35), (13.7, 0.9), stroke: 0.7pt + ink, mark: (end: ">"))
  line((6.35, 0.9), (6.35, 2.1), stroke: 0.7pt + bad, mark: (end: ">"))
})
