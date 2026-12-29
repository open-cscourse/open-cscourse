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

  // Left Plot: Bare throughput vs Dual-SLO Goodput
  content((4.5, 5.42), text(weight: "bold")[双重 SLO 下的裸吞吐与有效吞吐拐点])

  // Axes: origin at (1.1, 0.95), X to 8.4 (RPS 6..19), Y to 4.95 (0..15 req/s)
  line((1.1, 0.95), (8.4, 0.95), mark: (end: ">"), stroke: 0.9pt + ink)
  line((1.1, 0.95), (1.1, 4.95), mark: (end: ">"), stroke: 0.9pt + ink)
  content((4.75, 0.16), text(size: 7.5pt, fill: muted)[请求到达率 (请求/秒)])
  content((0.55, 4.75), text(size: 7.3pt, fill: muted)[吞吐])

  // y = 0.95 + val * 0.25
  // 8 -> 2.95; 13 -> 4.20; 13.9 -> 4.42; 5.6 -> 2.35; 0.0 -> 0.97
  for (rps, xpos) in (("8", 2.2), ("13", 4.95), ("15.5", 6.32), ("18", 7.70)) {
    line((xpos, 0.95), (xpos, 0.84), stroke: 0.8pt + ink)
    content((xpos, 0.65), text(size: 7.2pt)[#rps])
  }
  for (yv, ypos) in (("5", 2.20), ("10", 3.45), ("14", 4.45)) {
    line((1.1, ypos), (0.98, ypos), stroke: 0.8pt + ink)
    content((0.72, ypos), text(size: 7.2pt)[#yv])
  }

  line((2.2, 2.95), (4.95, 4.20), (6.32, 4.42), (7.70, 4.42),
    stroke: (paint: ink, thickness: 1.1pt, dash: "dashed"))
  content((6.75, 4.76), text(size: 7.5pt, fill: ink)[裸吞吐 13.9])

  line((2.2, 2.95), (4.95, 4.20), stroke: 1.4pt + accent)
  line((4.95, 4.20), (6.32, 2.35), (7.70, 0.97), stroke: 1.4pt + bad)

  circle((2.2, 2.95), radius: 0.09, fill: accent, stroke: none)
  circle((4.95, 4.20), radius: 0.11, fill: accent, stroke: none)
  circle((6.32, 2.35), radius: 0.10, fill: bad, stroke: none)
  circle((7.70, 0.97), radius: 0.10, fill: bad, stroke: none)

  content((3.65, 4.55), text(size: 7.4pt, weight: "bold", fill: accent)[最优拐点 13.0])
  content((7.45, 2.70), text(size: 7.3pt, fill: bad)[有效吞吐塌陷])

  // Right Panel: Why GPU compute util fails & KV watermark autoscaling works
  content((12.85, 5.42), text(weight: "bold")[解码期扩缩容指标失真与修正])

  rect((9.2, 3.05), (16.5, 4.88), radius: 4pt, fill: bad_soft, stroke: 1.0pt + bad)
  content((12.85, 4.42), text(weight: "bold", fill: bad)[误导指标: 算力利用率仅 8.7%])
  content((12.85, 3.86), text(size: 7.5pt)[128 并发长序列每步读 67.5 GB 显存])
  content((12.85, 3.38), text(size: 7.5pt, fill: bad)[HBM 带宽已饱和, 算力阈值扩缩器漏报])

  rect((9.2, 0.65), (16.5, 2.52), radius: 4pt, fill: accent_soft, stroke: 1.1pt + accent)
  content((12.85, 2.08), text(weight: "bold", fill: accent)[精准信号: KV 水位与排队词元深度])
  content((12.85, 1.52), text(size: 7.5pt)[`kv_cache_usage >= 82%` 或排队 `>= 3` 步])
  content((12.85, 1.02), text(size: 7.5pt, fill: muted)[联动持久权重流式加载快速扩容实例])

  line((12.85, 3.05), (12.85, 2.52), mark: (end: ">"), stroke: 1.0pt + accent)
})
