#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 外框背景（大画布，使 check_svg_boxes 忽略全画布外框）
  rect((0, 0), (17.5, 7.6), radius: 0.16, fill: grey.lighten(30%), stroke: 0.75pt + ink.lighten(45%))
  content((8.75, 7.15), anchor: "center", [*PCIe 5.0 x16 有效净荷带宽随最大载荷尺寸 MPS 与信用窗口的变化*])

  // 坐标系原点 (2.0, 1.3)，宽 13.6 (x: 2.0..15.6)，高 5.1 (y: 1.3..6.4，对应 0..68 GB/s，每 GB/s = 0.075)
  let x0 = 2.0
  let y0 = 1.3
  let sy = 0.075

  // 网格横线与纵轴刻度 (0, 16, 32, 48, 64 GB/s)
  for gbs in (0, 16, 32, 48, 64) {
    let gy = y0 + gbs * sy
    line((x0, gy), (15.8, gy), stroke: 0.5pt + ink.lighten(72%))
    content((x0 - 0.25, gy), anchor: "east", tiny[#gbs])
  }
  content((0.95, 4.10), anchor: "center", small[有效带宽\ (GB/s)])

  // 物理编码后上限线 63.02 GB/s
  let y_raw = y0 + 63.02 * sy
  line((x0, y_raw), (15.8, y_raw), stroke: (paint: ink.lighten(20%), thickness: 0.8pt, dash: "dashed"))
  content((12.40, y_raw + 0.26), anchor: "center", tiny[物理层 128b/130b 编码带宽上限 63.02 GB/s])

  // 4 KiB CplD 信用上限线 16.38 GB/s (RTT = 250 ns)
  let y_cred = y0 + 16.38 * sy
  line((x0, y_cred), (15.8, y_cred), stroke: (paint: bad, thickness: 0.85pt, dash: "dashed"))
  content((11.95, y_cred + 0.28), anchor: "center", tiny(text(fill: bad)[4 KiB 完成信用池受限于 250 ns 往返延迟上限 16.38 GB/s]))

  // 坐标轴
  line((x0, y0), (16.0, y0), stroke: 0.9pt + ink, mark: arrow(ink))
  line((x0, y0), (x0, 6.65), stroke: 0.9pt + ink, mark: arrow(ink))
  content((9.0, 0.38), anchor: "center", small[单包有效载荷尺寸 MPS（字节，每包固定帧头与校验开销 22 B）])

  // 数据点：(序号 0..7, 标签, 有效带宽 GB/s, 净荷效率)
  // x 间距 1.80: 2.5, 4.3, 6.1, 7.9, 9.7, 11.5, 13.3, 15.1
  let pts = (
    (2.5, "8 B", 16.80, "26.7%"),
    (4.3, "32 B", 37.35, "59.3%"),
    (6.1, "64 B", 46.90, "74.4%"),
    (7.9, "128 B", 53.78, "85.3%"),
    (9.7, "256 B", 58.03, "92.1%"),
    (11.5, "512 B", 60.42, "95.9%"),
    (13.3, "1024 B", 61.69, "97.9%"),
    (15.1, "4096 B", 62.68, "99.5%"),
  )

  let coords = pts.map(p => (p.at(0), y0 + p.at(2) * sy))
  line(..coords, stroke: 1.35pt + accent)

  for p in pts {
    let px = p.at(0)
    let py = y0 + p.at(2) * sy
    line((px, y0), (px, y0 - 0.12), stroke: 0.8pt + ink)
    content((px, y0 - 0.34), anchor: "center", tiny[#p.at(1)])
    circle((px, py), radius: 0.10, fill: accent, stroke: 0.8pt + white)
  }

  // 关键数值标注
  content((3.10, y0 + 16.80 * sy + 0.42), anchor: "center", tiny(text(fill: accent)[16.80（26.7%）]))
  content((6.10, y0 + 46.90 * sy - 0.42), anchor: "center", tiny(text(fill: accent)[46.90（74.4%）]))
  content((9.70, y0 + 58.03 * sy - 0.42), anchor: "center", tiny(text(fill: accent)[58.03（92.1%）]))
  content((15.05, y0 + 62.68 * sy - 0.42), anchor: "center", tiny(text(fill: accent)[62.68（99.5%）]))
})
