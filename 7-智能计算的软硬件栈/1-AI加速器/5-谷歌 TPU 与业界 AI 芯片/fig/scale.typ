// 从单颗芯片扩展到机架级超节点：单机柜内采用铜背板高速全互连，
// 跨机柜推向数百颗芯片时则必须引入光互连。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 单颗芯片
  content((1.1, 3.6), anchor: "north", small[单颗芯片])
  unit(draw, (0.3, 1.5), (1.9, 2.8), [加速卡])
  content((1.1, 1.2), anchor: "north", text(size: 6pt)[受限于单卡算力与\ 高带宽存储容量])
  // 单机柜铜互连超节点
  content((5.1, 3.6), anchor: "north", small[单机柜铜互连超节点])
  rect((4.0, 1.15), (6.2, 2.85), stroke: 0.9pt + ink, fill: white)
  for r in range(5) {
    rect((4.15, 1.3 + r * 0.3), (6.05, 1.3 + r * 0.3 + 0.22),
      fill: if r == 4 { accent.lighten(55%) } else { accent.lighten(85%) }, stroke: 0.3pt + accent)
  }
  content((5.1, 2.6), text(size: 5.5pt)[交换板])
  content((5.1, 1.0), anchor: "north", text(size: 6pt)[
    如 NVL72 集成 72 颗芯片，\ 机柜内距离短，铜背板成本可控])
  // 跨机柜光互连超节点
  content((9.7, 3.6), anchor: "north", small[跨机柜光互连超节点])
  for k in range(3) {
    let x0 = 8.2 + k * 1.1
    rect((x0, 1.35), (x0 + 0.85, 2.85), stroke: 0.8pt + ink, fill: white)
    for r in range(4) {
      rect((x0 + 0.1, 1.48 + r * 0.31), (x0 + 0.75, 1.48 + r * 0.31 + 0.21),
        fill: accent.lighten(85%), stroke: 0.3pt + accent)
    }
  }
  line((9.05, 2.1), (9.3, 2.1), stroke: 0.9pt + warn)
  line((10.15, 2.1), (10.4, 2.1), stroke: 0.9pt + warn)
  content((9.7, 1.15), anchor: "north", text(size: 6pt)[
    如 CloudMatrix 跨越十余机柜，\ 超出铜缆距离后需改用光模块])
  content((0.0, 0.25), anchor: "north-west", small[
    两种超节点都在把更多芯片聚合成单一高速域，规模与介质共同决定成本与功耗。])
})
