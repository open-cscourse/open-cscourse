#import "@preview/cetz:0.5.3"

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let muted = rgb("#5C6B77")
#let soft-accent = rgb("#E3FAFC")
#let soft-bad = rgb("#FFF5F5")
#let soft-gray = rgb("#F1F5F9")

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  // Left panel: Gang & Topology-Aware Scheduling
  content((3.85, 6.18), text(size: 8.8pt, weight: "bold")[成组拓扑感知调度])

  rect((0.3, 4.70), (7.4, 5.75), radius: 3pt, fill: soft-gray, stroke: 0.85pt + ink)
  content((3.85, 5.42), text(size: 7.9pt, weight: "bold")[成组调度 (Slurm / Volcano)])
  content((3.85, 4.96), text(size: 7.3pt, fill: muted)[全有或全无分配, 消除资源死锁])

  line((3.85, 4.70), (3.85, 4.12), mark: (end: ">", fill: accent), stroke: 0.9pt + accent)

  rect((0.3, 2.12), (7.4, 4.12), radius: 3pt, fill: soft-accent, stroke: 0.95pt + accent)
  content((3.85, 3.70), text(size: 7.9pt, weight: "bold", fill: accent)[同一胖树子树独占 48 节点])
  content((3.85, 3.12), text(size: 7.3pt)[单机单容器 -> torchrun 起 8 进程])
  content((3.85, 2.54), text(size: 7.2pt, fill: muted)[c10d 会合建组, 规避跨子树收敛])

  rect((0.3, 0.35), (7.4, 1.48), radius: 3pt, fill: soft-bad, stroke: (paint: bad, thickness: 0.85pt, dash: "dashed"))
  content((3.85, 1.12), text(size: 7.8pt, weight: "bold", fill: bad)[热备池 (4 台就绪节点)])
  content((3.85, 0.64), text(size: 7.2pt)[坏机隔离并热替, 保持原并行度])
  line((3.85, 1.48), (3.85, 2.12), mark: (end: ">", fill: bad), stroke: 0.85pt + bad)

  // Divider
  line((8.0, 0.25), (8.0, 6.15), stroke: (paint: rgb("#CBD5E1"), thickness: 0.7pt))

  // Right panel: 3-stage cluster bring-up funnel
  content((12.50, 6.18), text(size: 8.8pt, weight: "bold")[三阶段上线验收漏斗])

  // Stage 1
  rect((8.45, 4.62), (16.55, 5.75), radius: 3pt, fill: soft-gray, stroke: 0.85pt + ink)
  content((12.50, 5.38), text(size: 7.9pt, weight: "bold")[阶段一: 单机硬件压测])
  content((12.50, 4.90), text(size: 7.2pt)[GEMM 查降频与静默损坏, 测链路带宽])

  line((12.50, 4.62), (12.50, 4.18), mark: (end: ">", fill: ink), stroke: 0.85pt + ink)

  // Stage 2
  rect((8.85, 3.05), (16.15, 4.18), radius: 3pt, fill: white, stroke: 0.85pt + ink)
  content((12.50, 3.82), text(size: 7.9pt, weight: "bold")[阶段二: 功能与存储冒烟])
  content((12.50, 3.34), text(size: 7.2pt)[权限认证, 容器驱动注入, 并发 FIO])

  line((12.50, 3.05), (12.50, 2.60), mark: (end: ">", fill: accent), stroke: 0.9pt + accent)

  // Stage 3
  rect((9.25, 1.48), (15.75, 2.60), radius: 3pt, fill: soft-accent, stroke: 0.95pt + accent)
  content((12.50, 2.24), text(size: 7.9pt, weight: "bold", fill: accent)[阶段三: 通信与负载验收])
  content((12.50, 1.76), text(size: 7.2pt)[NCCL busbw 达标, 端到端剔除慢节点])

  line((12.50, 1.48), (12.50, 1.08), mark: (end: ">", fill: accent), stroke: 1.0pt + accent)

  rect((10.35, 0.32), (14.65, 1.08), radius: 3pt, fill: accent, stroke: none)
  content((12.50, 0.70), text(size: 8.0pt, weight: "bold", fill: white)[交付训练作业上线])
})
