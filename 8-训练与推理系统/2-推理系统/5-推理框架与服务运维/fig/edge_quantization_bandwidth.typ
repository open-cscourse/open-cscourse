#import "@preview/cetz:0.5.3"

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let accent_soft = rgb("#E6F4F6")
#let bad_soft = rgb("#FDECEC")
#let panel = rgb("#F5F7F9")
#let border = rgb("#CBD5E1")
#let muted = rgb("#52606D")

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  // Left: On-device single-user constraint
  rect((0.3, 0.5), (4.5, 5.9), radius: 4pt, fill: panel, stroke: 1.0pt + ink)
  content((2.4, 5.30), text(weight: "bold")[端侧单用户硬约束])
  content((2.4, 4.45), text(size: 7.8pt)[并发批量恒为 1])
  content((2.4, 3.70), text(size: 7.8pt)[解码退化为 GEMV])
  content((2.4, 2.95), text(size: 7.8pt, fill: bad)[算术强度约 1 FLOP/B])
  content((2.4, 2.10), text(size: 7.6pt, fill: muted)[笔记本统一内存参考:])
  content((2.4, 1.45), text(size: 7.8pt, weight: "bold")[带宽上限 100 GB/s])

  // Top path: BF16 16 GB weights
  rect((5.4, 3.55), (16.4, 5.9), radius: 4pt, fill: bad_soft, stroke: 1.0pt + bad)
  content((10.9, 5.40), text(weight: "bold", fill: bad)[BF16 半精度部署路径 (8B 模型权重 16 GB)])
  rect((5.8, 4.40), (15.8, 4.95), fill: white, stroke: 0.8pt + bad)
  content((10.8, 4.68), text(size: 7.6pt, fill: bad)[每生成一个词元均需横跨总线完整读取 16 GB 权重])
  content((10.9, 3.95), text(size: 7.9pt, fill: bad)[理论极限 160 ms/词元 (6.2 词元/秒), 8 GB 至 16 GB 设备内存溢出])

  // Bottom path: 4-bit AWQ / GGUF 4.5 GB weights
  rect((5.4, 0.5), (16.4, 2.95), radius: 4pt, fill: accent_soft, stroke: 1.1pt + accent)
  content((10.9, 2.48), text(weight: "bold", fill: accent)[4 比特分组量化路径 (GGUF / AWQ, 权重压缩至 4.5 GB)])
  rect((5.75, 1.45), (10.75, 2.02), fill: white, stroke: 0.8pt + accent)
  content((8.25, 1.73), text(size: 7.0pt)[AWQ 1% 显著通道 + SIMD 重排])
  rect((11.05, 1.45), (16.05, 2.02), fill: white, stroke: 0.8pt + accent)
  content((13.55, 1.73), text(size: 7.0pt)[寄存器内融合反量化与 GEMV])
  content((10.9, 0.92), text(size: 7.9pt, fill: ink)[单步耗时降至 45 ms/词元 (22.2 词元/秒), 跨越人类流畅阅读阈值])

  line((4.5, 4.65), (5.4, 4.65), mark: (end: ">"), stroke: 0.95pt + bad)
  line((4.5, 1.75), (5.4, 1.75), mark: (end: ">"), stroke: 0.95pt + accent)
})
