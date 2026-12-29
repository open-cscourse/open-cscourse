// 7.3.3 拓扑执行步下的瞬态张量闭区间生命周期与原地覆盖安全判定
#import "common.typ": *
#show: page-setup

#canvas(length: 0.78cm, {
  import draw: *
  let lw = 9.5
  let gap = 0.7
  let rw = 7.3

  // (a) 左栏：6 步拓扑序列下的活跃生命周期闭区间
  rect((0.0, 0.0), (lw, 7.9), radius: 0.18, fill: grey-f, stroke: 0.85pt + grey-s)
  content((lw / 2, 7.38), anchor: "center", weight: "medium", [（a）拓扑执行步下的活跃生命周期闭区间])

  let gx0 = 2.45
  let dt = 1.18
  for step in range(6) {
    let tx = gx0 + step * dt
    line((tx, 0.75), (tx, 6.55), stroke: (paint: grey-s.lighten(45%), thickness: 0.55pt, dash: "dotted"))
    content((tx, 6.80), anchor: "center", sm([步#str(step)]))
  }

  let bars = (
    (5.95, [T0 (8M)], 0, 4, blue-s, blue-f),
    (5.00, [T1 (12M)], 1, 2, green-s, green-f),
    (4.05, [T2 (12M)], 2, 3, orange-s, orange-f),
    (3.10, [T3 (16M)], 3, 4, blue-s, blue-f),
    (2.15, [T4 (8M)], 4, 5, green-s, green-f),
    (1.20, [T5 (8M)], 5, 5, orange-s, orange-f),
  )
  for (yc, lbl, b_s, d_s, sc, fc) in bars {
    content((1.95, yc), anchor: "east", sm(lbl))
    let pad = if b_s == d_s { 0.48 } else { 0.38 }
    let bx1 = gx0 + b_s * dt - pad
    let bx2 = gx0 + d_s * dt + pad
    box-node(draw, (bx1, yc - 0.36), (bx2, yc + 0.36),
      sm(raw("[" + str(b_s) + "," + str(d_s) + "]")), fill-c: fc, stroke-c: sc, rad: 0.10)
  }

  // (b) 右栏：单射算子原地覆盖（In-place）安全判定对照
  let x1 = lw + gap
  rect((x1, 0.0), (x1 + rw, 7.9), radius: 0.18, fill: blue-bg, stroke: 0.85pt + blue-s)
  content((x1 + rw / 2, 7.38), anchor: "center", text(fill: blue-s, weight: "medium")[（b）原地覆盖安全判定对照])

  box-node(draw, (x1 + 0.55, 4.30), (x1 + rw - 0.55, 6.75),
    [步 1 消费 `T0` 产出 `T1` \ #sm(text(fill: red-s)[禁止原地覆盖，步 4 残差仍需读 `T0` \ 且尺寸 8M 与 12M 不等])],
    fill-c: red-f, stroke-c: red-s)

  box-node(draw, (x1 + 0.55, 1.45), (x1 + rw - 0.55, 3.90),
    [步 2 单射消费 `T1` 产出 `T2` \ #sm(text(fill: green-s)[允许原地覆盖，尺寸同为 12 MiB \ 且步 2 确系 `T1` 末次消费步])],
    fill-c: green-f, stroke-c: green-s)

  content((x1 + rw / 2, 0.72), anchor: "center", sm[单射同尺寸且末次消费方可共享原偏移])
})
