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

  // Top Control Plane
  rect((4.2, 4.38), (16.7, 5.55), radius: 4pt, fill: accent_soft, stroke: 1.0pt + accent)
  content((10.45, 5.16), text(weight: "bold", fill: accent)[分布式控制面: 资源规划器弹性调整 P/D 实例配比 + 租约注册表])
  content((10.45, 4.68), text(size: 7.5pt, fill: ink)[键值事件平面实时广播块驻留与淘汰状态, 重建全局缓存视图])

  // Left: Global KV-aware Smart Router
  rect((0.0, 1.85), (3.7, 3.95), radius: 4pt, fill: panel, stroke: 1.0pt + ink)
  content((1.85, 3.48), text(weight: "bold")[全局智能路由器])
  content((1.85, 2.90), text(size: 7.4pt, fill: muted)[最长前缀缓存亲和])
  content((1.85, 2.32), text(size: 6.5pt, fill: accent)[`lookup(tokens, mm_hash)`])

  // Event feedback arrow from control plane to router
  line((4.2, 4.95), (1.85, 4.95), (1.85, 3.95), mark: (end: ">"), stroke: (paint: accent, thickness: 0.9pt, dash: "dashed"))

  // Middle-Left: Prefill Pool
  rect((4.45, 1.85), (9.55, 3.95), radius: 4pt, fill: white, stroke: 1.0pt + accent)
  content((7.00, 3.52), text(weight: "bold", fill: accent)[预填充实例池 (如 8 × TP1)])
  content((7.00, 2.90), text(size: 7.7pt)[算力密集, 复用已命中前缀])
  content((7.00, 2.32), text(size: 7.4pt, fill: muted)[仅并行计算新增提示词元 KV])

  line((3.7, 2.90), (4.45, 2.90), mark: (end: ">"), stroke: 0.95pt + ink)

  // Async KV transfer via NIXL
  line((9.55, 2.90), (11.45, 2.90), mark: (end: ">"), stroke: 1.1pt + accent)
  content((10.50, 3.35), text(size: 7.4pt, weight: "bold", fill: accent)[NIXL 传输])
  content((10.50, 2.45), text(size: 7.1pt, fill: muted)[异步 RDMA])

  // Middle-Right: Decode Pool
  rect((11.45, 1.85), (16.7, 3.95), radius: 4pt, fill: white, stroke: 1.0pt + ink)
  content((14.07, 3.52), text(weight: "bold")[解码实例池 (如 1 × TP8)])
  content((14.07, 2.90), text(size: 7.7pt)[高聚合显存带宽步进生成])
  content((14.07, 2.32), text(size: 7.4pt, fill: muted)[关闭本地前缀树以节约显存])

  // Bottom: KVBM 4-tier hierarchy
  rect((4.2, 0.35), (16.7, 1.40), radius: 4pt, fill: panel, stroke: 0.9pt + border)
  content((10.45, 0.87), text(size: 7.3pt)[KVBM 四级存储: G1 GPU 显存 ↔ G2 主机内存 ↔ G3 本地固态盘 ↔ G4 远端存储])

  line((7.00, 1.85), (7.00, 1.40), mark: (end: ">", start: ">"), stroke: 0.85pt + accent)
  line((14.07, 1.85), (14.07, 1.40), mark: (end: ">", start: ">"), stroke: 0.85pt + muted)
  line((7.00, 3.95), (7.00, 4.38), mark: (end: ">"), stroke: (paint: accent, thickness: 0.8pt, dash: "dashed"))
  line((14.07, 3.95), (14.07, 4.38), mark: (end: ">"), stroke: (paint: accent, thickness: 0.8pt, dash: "dashed"))
})
