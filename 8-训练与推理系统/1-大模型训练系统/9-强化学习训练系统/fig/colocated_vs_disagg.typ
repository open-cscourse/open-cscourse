#import "@preview/cetz:0.5.3"

#let accent = rgb("#0B7285")
#let accent_bg = rgb("#E6F4F7")
#let ink = rgb("#1F2D3A")
#let muted = rgb("#5C6F82")
#let bad = rgb("#C92A2A")
#let bad_bg = rgb("#FDECEC")
#let neutral_bg = rgb("#F4F6F8")

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  // 上半部：同卡时分复用
  content((0.0, 6.7), anchor: "west", text(weight: "bold")[同卡时分复用 (Colocated)：严格同策略，受制于长尾空等与显存交接])

  content((1.3, 5.5), text(size: 8pt)[全集群 GPU])
  rect((2.7, 4.95), (6.5, 6.05), fill: accent_bg, stroke: 0.9pt + accent)
  content((4.6, 5.5), text(size: 7.8pt)[采样批次 t + 长尾等待])
  rect((6.5, 4.95), (7.8, 6.05), fill: bad_bg, stroke: 0.9pt + bad)
  content((7.15, 5.5), text(size: 7.4pt, fill: bad)[切换])
  rect((7.8, 4.95), (9.5, 6.05), fill: neutral_bg, stroke: 0.9pt + ink)
  content((8.65, 5.5), text(size: 7.8pt)[训练 t])

  rect((9.5, 4.95), (13.3, 6.05), fill: accent_bg, stroke: 0.9pt + accent)
  content((11.4, 5.5), text(size: 7.8pt)[采样 t+1 + 长尾等待])
  rect((13.3, 4.95), (14.6, 6.05), fill: bad_bg, stroke: 0.9pt + bad)
  content((13.95, 5.5), text(size: 7.4pt, fill: bad)[切换])
  rect((14.6, 4.95), (16.3, 6.05), fill: neutral_bg, stroke: 0.9pt + ink)
  content((15.45, 5.5), text(size: 7.8pt)[训练 t+1])

  // 下半部：分离式一拍有界陈旧异步流水
  content((0.0, 4.0), anchor: "west", text(weight: "bold", fill: accent)[分离式一拍异步流水 (Disaggregated)：双池并行重叠，RDMA 流式广播])

  content((1.3, 2.95), text(size: 8pt)[采样池 70%])
  rect((2.7, 2.45), (6.5, 3.45), fill: accent_bg, stroke: 0.9pt + accent)
  content((4.6, 2.95), text(size: 7.8pt)[连续采样批次 t])
  rect((6.7, 2.45), (10.5, 3.45), fill: accent_bg, stroke: 0.9pt + accent)
  content((8.6, 2.95), text(size: 7.8pt)[连续采样批次 t+1])
  rect((10.7, 2.45), (14.5, 3.45), fill: accent_bg, stroke: 0.9pt + accent)
  content((12.6, 2.95), text(size: 7.8pt)[连续采样批次 t+2])

  content((1.3, 1.35), text(size: 8pt)[训练池 30%])
  rect((2.7, 0.85), (6.5, 1.85), fill: white, stroke: (paint: muted, thickness: 0.8pt, dash: "dashed"))
  content((4.6, 1.35), text(size: 7.6pt, fill: muted)[首拍流水线预热])
  rect((6.7, 0.85), (10.5, 1.85), fill: neutral_bg, stroke: 0.9pt + ink)
  content((8.6, 1.35), text(size: 7.8pt)[训练批次 t (更新权重)])
  rect((10.7, 0.85), (14.5, 1.85), fill: neutral_bg, stroke: 0.9pt + ink)
  content((12.6, 1.35), text(size: 7.8pt)[训练批次 t+1 (滞后 1 拍)])

  // 轨迹发送与 RDMA 权重回传箭头
  line((6.5, 2.7), (6.7, 1.6), mark: (end: ">"), stroke: 0.9pt + ink)
  line((10.5, 1.6), (10.7, 2.7), mark: (end: ">"), stroke: 1pt + bad)
  content((15.5, 1.9), text(size: 7.6pt, fill: bad)[RDMA 推新权重])

  // 时间轴
  line((2.7, 0.25), (16.4, 0.25), mark: (end: ">"), stroke: 0.9pt + muted)
  content((15.5, -0.15), text(size: 7.6pt, fill: muted)[墙钟时间 (快约 2×)])
})
