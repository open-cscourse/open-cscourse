// 6.2.3 多头注意力 MHA、分组查询注意力 GQA 与多头潜注意力 MLA 键值缓存压缩演进图。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 阶段一 MHA
  content((2.6, 6.35), anchor: "center", text(fill: slate-s, weight: "bold")[多头注意力 MHA])
  for i in range(4) {
    let cx = 0.65 + i * 1.30
    bnode(draw, (cx - 0.52, 4.65), (cx + 0.52, 5.55), [$q_#(i+1)$], fill: slate-f, stroke-c: slate-s)
    bnode(draw, (cx - 0.56, 2.55), (cx + 0.56, 3.65), small[$k_#(i+1), v_#(i+1)$], fill: orange-f, stroke-c: orange-s)
    line((cx, 4.65), (cx, 3.65), stroke: 0.75pt + orange-s, mark: arr(orange-s))
  }
  bnode(draw, (0.10, 0.35), (5.10, 1.85),
    [逐头独立缓存键值 \ 3.75 MiB / 词元],
    fill: orange-f, stroke-c: orange-s)

  // 阶段二 GQA
  content((8.7, 6.35), anchor: "center", text(fill: blue-s, weight: "bold")[分组查询注意力 GQA])
  for i in range(4) {
    let cx = 6.75 + i * 1.30
    bnode(draw, (cx - 0.52, 4.65), (cx + 0.52, 5.55), [$q_#(i+1)$], fill: slate-f, stroke-c: slate-s)
  }
  for g in range(2) {
    let gx = 7.40 + g * 2.60
    bnode(draw, (gx - 1.12, 2.55), (gx + 1.12, 3.65), [组共享 $k_#(g+1), v_#(g+1)$], fill: blue-f, stroke-c: blue-s)
    line((gx - 0.65, 4.65), (gx - 0.25, 3.65), stroke: 0.75pt + blue-s, mark: arr(blue-s))
    line((gx + 0.65, 4.65), (gx + 0.25, 3.65), stroke: 0.75pt + blue-s, mark: arr(blue-s))
  }
  bnode(draw, (6.20, 0.35), (11.20, 1.85),
    [组内查询头共享键值 \ 240 KiB / 词元],
    fill: blue-f, stroke-c: blue-s)

  // 阶段三 MLA
  content((14.9, 6.35), anchor: "center", text(fill: green-s, weight: "bold")[多头潜注意力 MLA])
  for i in range(4) {
    let cx = 12.95 + i * 1.30
    bnode(draw, (cx - 0.52, 4.65), (cx + 0.52, 5.55), [$tilde(q)_#(i+1)$], fill: blue-f, stroke-c: blue-s)
    line((cx, 4.65), (13.95, 3.65), stroke: 0.7pt + green-s, mark: arr(green-s))
    line((cx, 4.65), (16.65, 3.65), stroke: (paint: orange-s, thickness: 0.65pt, dash: "dashed"))
  }
  bnode(draw, (12.30, 2.55), (15.50, 3.65), [潜向量 $c_t^(K V)$], fill: green-f, stroke-c: green-s)
  bnode(draw, (15.70, 2.55), (17.60, 3.65), small[位置键 $k_t^R$], fill: orange-f, stroke-c: orange-s)
  bnode(draw, (12.30, 0.35), (17.55, 1.85),
    [联合低秩潜压缩 \ 67.5 KiB / 词元],
    fill: green-f, stroke-c: green-s)
})
