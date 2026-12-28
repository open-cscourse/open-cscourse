// 5.2.6 AoS、SoA 与混合分块 AoSoA 缓存行有效载荷对比及二维莫顿 Z 阶空间填充曲线图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左区 [0, 8.95]: 三种数据结构在 64B 缓存行中的单字段扫描对比
  let lx = 0.0
  let rw = 8.95
  rect((lx, 0.10), (lx + rw, 6.50), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((lx + rw / 2, 6.18), anchor: "center",
    small[*扫描粒子质量字段 `m`（`FP64`）时的 `64 B` 缓存行与 SIMD 加载*])

  let cw = 0.96
  let sx = 0.63

  // 1. AoS
  content((sx, 5.58), anchor: "west",
    tiny(text(fill: warn)[*结构体数组 AoS*（有效载荷 `25%`，向量化受制于慢速 `VGATHER`）]))
  let aos_lbls = (`x0`, `y0`, `z0`, `m0`, `x1`, `y1`, `z1`, `m1`)
  for i in range(8) {
    let hot = (i == 3) or (i == 7)
    let fc = if hot { warn.lighten(58%) } else { white }
    let sc = if hot { warn } else { ink.lighten(40%) }
    rect((sx + i * cw, 4.78), (sx + (i + 1) * cw, 5.34), fill: fc, stroke: 0.7pt + sc)
    content((sx + (i + 0.5) * cw, 5.06), anchor: "center", tiny(aos_lbls.at(i)))
  }
  content((lx + rw / 2, 4.50), anchor: "center",
    tiny[单条 `64 B` 缓存行混装 2 个结构体，6 个冷字段陪跑浪费四分之三带宽])

  // 2. SoA
  content((sx, 3.92), anchor: "west",
    tiny(text(fill: okcol)[*数组结构体 SoA*（有效载荷 `100%`，单条 512 位连续 SIMD 满载）]))
  let soa_lbls = (`m0`, `m1`, `m2`, `m3`, `m4`, `m5`, `m6`, `m7`)
  for i in range(8) {
    rect((sx + i * cw, 3.12), (sx + (i + 1) * cw, 3.68),
      fill: okcol.lighten(62%), stroke: 0.75pt + okcol)
    content((sx + (i + 0.5) * cw, 3.40), anchor: "center", tiny(soa_lbls.at(i)))
  }
  content((lx + rw / 2, 2.84), anchor: "center",
    tiny[同类热字段连续紧排，冷字段零搬运；但单实体多字段跨页分散])

  // 3. AoSoA
  content((sx, 2.26), anchor: "west",
    tiny(text(fill: accent)[*混合分块 AoSoA*（按 SIMD 宽 $V = 8$ 分块，兼顾向量加载与页局部性）]))
  let blk_lbls = ([`x0..x7`\ (`64 B`)], [`y0..y7`\ (`64 B`)], [`z0..z7`\ (`64 B`)], [`m0..m7`\ (`64 B`)])
  let bw4 = 2 * cw
  for b in range(4) {
    let hot = (b == 3)
    let fc = if hot { accent.lighten(62%) } else { white }
    let sc = if hot { accent } else { ink.lighten(35%) }
    rect((sx + b * bw4, 1.24), (sx + (b + 1) * bw4, 2.00), fill: fc, stroke: 0.75pt + sc)
    content((sx + (b + 0.5) * bw4, 1.62), anchor: "center", align(center, tiny(blk_lbls.at(b))))
  }
  content((lx + rw / 2, 0.68), anchor: "center",
    align(center, tiny[每个字段块恰占整条 `64 B` 缓存行供 8 路 SIMD 连续加载 \ 同组 8 个实体的全部字段相邻存放，收敛于单个 TLB 页内]))

  // 右区 [9.26, 13.86]: 二维莫顿 Z 阶空间填充曲线
  let rx1 = 9.26
  let rx2 = 13.86
  let rw2 = rx2 - rx1
  rect((rx1, 0.10), (rx2, 6.50), radius: 0.12, fill: purple.lighten(95%), stroke: 0.8pt + purple)
  content((rx1 + rw2 / 2, 6.18), anchor: "center",
    small(text(fill: purple)[*莫顿 Z 阶空间填充曲线*]))

  let gs = 0.80
  let gx = rx1 + (rw2 - 4 * gs) / 2
  let gy = 2.24

  rect((gx, gy + 2 * gs), (gx + 2 * gs, gy + 4 * gs), fill: accent.lighten(84%), stroke: none)
  rect((gx + 2 * gs, gy + 2 * gs), (gx + 4 * gs, gy + 4 * gs), fill: okcol.lighten(84%), stroke: none)
  rect((gx, gy), (gx + 2 * gs, gy + 2 * gs), fill: gold.lighten(84%), stroke: none)
  rect((gx + 2 * gs, gy), (gx + 4 * gs, gy + 2 * gs), fill: purple.lighten(84%), stroke: none)

  for r in range(4) {
    for c in range(4) {
      rect((gx + c * gs, gy + (3 - r) * gs), (gx + (c + 1) * gs, gy + (4 - r) * gs),
        fill: none, stroke: 0.5pt + ink.lighten(35%))
    }
  }

  let z_pts = ()
  for z in range(16) {
    let bx = (calc.rem(z, 2)) + 2 * calc.rem(calc.quo(z, 4), 2)
    let by = calc.rem(calc.quo(z, 2), 2) + 2 * calc.rem(calc.quo(z, 8), 2)
    let px = gx + (bx + 0.5) * gs
    let py = gy + (3.5 - by) * gs
    z_pts.push((px, py))
    circle((px, py), radius: 0.155, fill: white, stroke: 0.65pt + purple)
    content((px, py), anchor: "center", tiny[#z])
  }
  for k in range(15) {
    line(z_pts.at(k), z_pts.at(k + 1), stroke: 0.9pt + purple)
  }

  content((rx1 + rw2 / 2, 1.15), anchor: "center",
    align(center, tiny[坐标位交织 $(x_1 x_0, y_1 y_0)$ \ 映射为地址 $y_1 x_1 y_0 x_0$ \ 任意 $2^m times 2^m$ 二维象限 \ 在一维内存中严格连续 \ 兼顾横向与纵向空间局部性]))
})
