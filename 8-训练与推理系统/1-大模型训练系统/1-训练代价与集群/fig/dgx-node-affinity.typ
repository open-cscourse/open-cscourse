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

  // Top: Dual CPU sockets (NUMA 0 and NUMA 1)
  rect((0.3, 4.95), (6.5, 5.75), radius: 3pt, fill: soft-gray, stroke: 0.8pt + ink)
  content((3.40, 5.35), text(size: 7.9pt, weight: "bold")[CPU 插槽 0 与本地内存 (NUMA 0)])

  rect((10.05, 4.95), (16.25, 5.75), radius: 3pt, fill: soft-gray, stroke: 0.8pt + ink)
  content((13.15, 5.35), text(size: 7.9pt, weight: "bold")[CPU 插槽 1 与本地内存 (NUMA 1)])

  // UPI cross-socket link (warning)
  line((6.5, 5.35), (10.05, 5.35), mark: (start: ">", end: ">", fill: bad), stroke: (paint: bad, thickness: 1.0pt, dash: "dashed"))
  content((8.275, 5.65), text(size: 7.1pt, weight: "bold", fill: bad)[UPI 跨插槽总线])
  content((8.275, 5.05), text(size: 6.9pt, fill: bad)[亲和绑定避免绕行])

  // 4 PCIe Gen5 Switch Complexes
  for i in range(4) {
    let x0 = 0.3 + i * 4.08
    let xc = x0 + 1.85
    let cpu_x = if i < 2 { 2.1 + i * 2.6 } else { 11.8 + (i - 2) * 2.6 }

    // Link CPU -> PCIe Switch
    line((cpu_x, 4.95), (xc, 4.20), stroke: 0.75pt + muted)

    // PCIe Switch box
    rect((x0, 3.48), (x0 + 3.70, 4.20), radius: 2.5pt, fill: white, stroke: 0.8pt + ink)
    content((xc, 3.84), text(size: 7.2pt, weight: "bold")[PCIe5 交换 #(i) (64 GB/s)])

    // Paired NIC box (left half) and GPU box (right half)
    let nic_x0 = x0
    let nic_x1 = x0 + 1.75
    let gpu_x0 = x0 + 1.95
    let gpu_x1 = x0 + 3.70

    line((x0 + 0.875, 3.48), (x0 + 0.875, 2.86), stroke: 0.75pt + accent)
    line((x0 + 2.825, 3.48), (x0 + 2.825, 2.86), stroke: 0.75pt + accent)

    rect((nic_x0, 1.82), (nic_x1, 2.86), radius: 2.5pt, fill: soft-accent, stroke: 0.8pt + accent)
    content((x0 + 0.875, 2.52), text(size: 7.2pt, weight: "bold", fill: accent)[网卡 #(2*i), #(2*i+1)])
    content((x0 + 0.875, 2.10), text(size: 6.7pt)[50 GB/s/卡])

    rect((gpu_x0, 1.82), (gpu_x1, 2.86), radius: 2.5pt, fill: soft-gray, stroke: 0.9pt + ink)
    content((x0 + 2.825, 2.52), text(size: 7.2pt, weight: "bold")[GPU #(2*i), #(2*i+1)])
    content((x0 + 2.825, 2.10), text(size: 6.5pt, fill: muted)[HBM 3.35T/s])

    // Link GPU -> NVSwitch fabric
    line((x0 + 2.825, 1.82), (x0 + 2.825, 1.15), mark: (start: ">", end: ">", fill: accent), stroke: 1.0pt + accent)
  }

  // Highlight GPUDirect RDMA zero-copy path on Switch 0 with clean white pill label
  bezier((2.95, 2.90), (1.05, 2.90), (2.65, 3.40), (1.35, 3.40), mark: (start: ">", end: ">", fill: bad), stroke: 1.15pt + bad)
  rect((0.35, 4.35), (4.65, 4.77), radius: 2pt, fill: white, stroke: 0.55pt + bad)
  content((2.50, 4.56), text(size: 6.9pt, weight: "bold", fill: bad)[GPUDirect RDMA 零拷贝直通])

  // Bottom: NVSwitch intra-node fabric
  rect((0.3, 0.15), (16.24, 1.15), radius: 3.5pt, fill: soft-accent, stroke: 1.0pt + accent)
  content((8.27, 0.82), text(size: 8.1pt, weight: "bold", fill: accent)[节点内 NVSwitch 全互连高速域 (8 卡任意两卡一跳等带宽)])
  content((8.27, 0.38), text(size: 7.4pt)[单卡单向 450 GB/s, 双向 900 GB/s, 承载张量与序列并行高频通信])
})
