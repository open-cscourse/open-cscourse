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

  // Left: GPU Compute Node
  rect((0.1, 1.55), (2.45, 4.45), radius: 3pt, fill: soft-gray, stroke: 0.9pt + ink)
  content((1.28, 3.35), text(size: 8.2pt, weight: "bold")[8 卡节点])
  content((1.28, 2.65), text(size: 7.4pt, fill: muted)[训练进程组])

  // Tier 1: Local NVMe Scratch
  rect((3.15, 1.55), (6.15, 4.45), radius: 3pt, fill: soft-accent, stroke: 0.9pt + accent)
  content((4.65, 3.92), text(size: 8.1pt, weight: "bold", fill: accent)[1. 本地 NVMe])
  content((4.65, 3.32), text(size: 7.8pt, weight: "bold")[约 14 GB/s])
  content((4.65, 2.72), text(size: 7.3pt)[单机私有易失])
  content((4.65, 2.12), text(size: 7.2pt, fill: muted)[热缓存与镜像])

  // Tier 2: Parallel File System
  rect((6.75, 1.55), (9.95, 4.45), radius: 3pt, fill: soft-accent, stroke: 0.9pt + accent)
  content((8.35, 3.92), text(size: 8.1pt, weight: "bold", fill: accent)[2. 并行文件系统])
  content((8.35, 3.32), text(size: 7.8pt, weight: "bold")[3 至 10 GB/s])
  content((8.35, 2.72), text(size: 7.3pt)[Lustre / GPFS])
  content((8.35, 2.12), text(size: 7.2pt, fill: muted)[大文件与检查点])

  // Tier 3: Shared NFS
  rect((10.45, 1.55), (13.15, 4.45), radius: 3pt, fill: white, stroke: 0.8pt + ink)
  content((11.80, 3.92), text(size: 8.1pt, weight: "bold")[3. 共享 NFS])
  content((11.80, 3.32), text(size: 7.8pt)[0.5 至 2.5 GB/s])
  content((11.80, 2.72), text(size: 7.3pt)[集群 POSIX])
  content((11.80, 2.12), text(size: 7.2pt, fill: muted)[代码与配置目录])

  // Tier 4: Object Storage
  rect((13.65, 1.55), (16.50, 4.45), radius: 3pt, fill: soft-gray, stroke: 0.8pt + ink)
  content((15.08, 3.92), text(size: 8.1pt, weight: "bold")[4. 对象存储湖])
  content((15.08, 3.32), text(size: 7.8pt)[百 TB 横向扩展])
  content((15.08, 2.72), text(size: 7.3pt)[S3 跨集群持久])
  content((15.08, 2.12), text(size: 7.2pt, fill: muted)[原始语料与归档])

  // Top flow: Corpus preparation & prefetch towards GPU
  line((15.08, 4.45), (15.08, 5.25), (8.35, 5.25), (8.35, 4.45), mark: (end: ">", fill: accent), stroke: 0.95pt + accent)
  content((11.75, 5.62), text(size: 7.6pt, weight: "bold", fill: accent)[分词打包为二进制大文件])

  line((8.00, 4.45), (8.00, 5.05), (4.65, 5.05), (4.65, 4.45), mark: (end: ">", fill: accent), stroke: 0.95pt + accent)
  content((6.32, 5.38), text(size: 7.5pt, fill: accent)[热分片预取])

  line((3.15, 3.35), (2.45, 3.35), mark: (end: ">", fill: accent), stroke: 1.1pt + accent)

  // Bottom flow: Checkpoint burst write & archival
  line((1.28, 1.55), (1.28, 0.72), (8.35, 0.72), (8.35, 1.55), mark: (end: ">", fill: bad), stroke: 1.1pt + bad)
  content((4.85, 0.30), text(size: 7.6pt, weight: "bold", fill: bad)[千卡检查点突发落盘 (绕开本地盘)])

  line((8.75, 1.55), (8.75, 0.72), (15.08, 0.72), (15.08, 1.55), mark: (end: ">", fill: muted), stroke: (paint: muted, thickness: 0.85pt, dash: "dashed"))
  content((12.10, 0.30), text(size: 7.5pt, fill: muted)[异步长期归档])
})
