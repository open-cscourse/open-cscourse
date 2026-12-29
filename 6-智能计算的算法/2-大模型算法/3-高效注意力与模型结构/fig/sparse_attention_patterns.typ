// 6.2.3 汇聚词元加滑动窗口稀疏掩码与原生稀疏注意力 NSA 块对齐三分支架构图。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左侧：7x7 汇聚加窗口因果掩码
  content((3.45, 6.45), anchor: "center", text(fill: slate-s, weight: "bold")[汇聚词元加滑动窗口掩码])
  let cs = 0.62
  let gx = 1.28
  let gy = 1.55
  for r in range(7) {
    for c in range(7) {
      let px = gx + c * cs
      let py = gy + (6 - r) * cs
      let is-sink = (c == 0 and c <= r)
      let is-win = (c > 0 and c <= r and (r - c) <= 2)
      let fc = if is-sink { orange-f } else if is-win { blue-f } else { slate-f }
      let sc = if is-sink { orange-s } else if is-win { blue-s } else { slate-s.lighten(55%) }
      rect((px, py), (px + cs - 0.05, py + cs - 0.05), fill: fc, stroke: 0.55pt + sc)
    }
  }
  bnode(draw, (0.20, 0.30), (3.30, 1.20), [首部汇聚槽], fill: orange-f, stroke-c: orange-s)
  bnode(draw, (3.60, 0.30), (6.70, 1.20), [近邻滑动窗口], fill: blue-f, stroke-c: blue-s)

  // 右侧：NSA 连续块三分支融合
  content((12.75, 6.45), anchor: "center", text(fill: green-s, weight: "bold")[原生稀疏注意力 NSA 连续块三分支])
  bnode(draw, (8.00, 4.90), (17.50, 5.95),
    [历史键值按 64 词元切分连续显存块],
    fill: slate-f, stroke-c: slate-s)

  bnode(draw, (7.90, 2.35), (10.90, 4.00),
    [分块池化 \ 全局粗筛],
    fill: slate-f, stroke-c: slate-s)
  bnode(draw, (11.25, 2.35), (14.25, 4.00),
    [动态选块 \ 整块载入],
    fill: green-f, stroke-c: green-s)
  bnode(draw, (14.60, 2.35), (17.60, 4.00),
    [滑动窗口 \ 近邻连贯],
    fill: blue-f, stroke-c: blue-s)

  line((9.40, 4.90), (9.40, 4.00), stroke: 0.75pt + slate-s, mark: arr(slate-s))
  line((12.75, 4.90), (12.75, 4.00), stroke: 0.75pt + green-s, mark: arr(green-s))
  line((16.10, 4.90), (16.10, 4.00), stroke: 0.75pt + blue-s, mark: arr(blue-s))
  line((10.90, 3.18), (11.25, 3.18), stroke: (paint: orange-s, thickness: 0.75pt, dash: "dashed"), mark: arr(orange-s))

  bnode(draw, (8.20, 0.30), (17.30, 1.45),
    [门控加权融合输出（对齐张量核心突发访存）],
    fill: green-f, stroke-c: green-s)
  line((9.40, 2.35), (10.80, 1.45), stroke: 0.75pt + slate-s, mark: arr(slate-s))
  line((12.75, 2.35), (12.75, 1.45), stroke: 0.75pt + green-s, mark: arr(green-s))
  line((16.10, 2.35), (14.70, 1.45), stroke: 0.75pt + blue-s, mark: arr(blue-s))
})
