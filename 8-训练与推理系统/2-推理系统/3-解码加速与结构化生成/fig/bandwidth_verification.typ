#import "common.typ": *

#show: fig_page

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  // 上半部：单步解码 1 个词元
  rect((0, 3.8), (16.6, 6.5), radius: 4pt, fill: panel, stroke: 0.7pt + border)
  content((0.3, 6.05), anchor: "west", text(size: 8.5pt, fill: ink)[单词元自回归解码（1 个位置，算术强度 1 FLOP/B）])

  // HBM 带宽条（满载）
  content((0.3, 5.25), anchor: "west", text(size: 8pt, fill: muted)[HBM3 读权重])
  rect((2.7, 4.95), (14.2, 5.55), radius: 2pt, fill: accent, stroke: none)
  content((8.45, 5.25), text(size: 8pt, fill: white)[搬运 16 GB 模型权重（耗时 4.78 ms，带宽占满）])

  // 张量核心算力条（极度闲置）
  content((0.3, 4.35), anchor: "west", text(size: 8pt, fill: muted)[张量核心算力])
  rect((2.7, 4.05), (3.15, 4.65), radius: 2pt, fill: bad, stroke: none)
  rect((3.15, 4.05), (14.2, 4.65), radius: 2pt, fill: white, stroke: (paint: border, thickness: 0.7pt, dash: "dashed"))
  content((8.7, 4.35), text(size: 8pt, fill: muted)[仅 16 GFLOP 有效运算，逾 99% 算力周期闲置])
  content((15.4, 4.8), text(size: 8.5pt, fill: ink)[产出 1 词元])

  // 下半部：单次并行验证 5 个词元
  rect((0, 0.3), (16.6, 3.1), radius: 4pt, fill: accent_light, stroke: 0.8pt + accent)
  content((0.3, 2.65), anchor: "west", text(size: 8.5pt, fill: accent)[单步并行验证前向（5 个候选位置，算术强度 5 FLOP/B 仍远低于 295 拐点）])

  content((0.3, 1.85), anchor: "west", text(size: 8pt, fill: muted)[HBM3 读权重])
  rect((2.7, 1.55), (14.2, 2.15), radius: 2pt, fill: accent, stroke: none)
  content((8.45, 1.85), text(size: 8pt, fill: white)[同样只搬运一次 16 GB 权重（墙上耗时仍约 4.78 ms）])

  content((0.3, 0.95), anchor: "west", text(size: 8pt, fill: muted)[张量核心算力])
  for i in range(5) {
    let x0 = 2.7 + i * 0.48
    rect((x0, 0.65), (x0 + 0.44, 1.25), radius: 1.5pt, fill: good, stroke: none)
  }
  rect((5.1, 0.65), (14.2, 1.25), radius: 2pt, fill: white, stroke: (paint: accent_mid, thickness: 0.7pt, dash: "dashed"))
  content((9.65, 0.95), text(size: 8pt, fill: ink)[80 GFLOP 填入闲置算力槽，并行算出 5 个分布])
  content((15.4, 1.4), text(size: 8.5pt, fill: good)[验证 5 位置])
})
