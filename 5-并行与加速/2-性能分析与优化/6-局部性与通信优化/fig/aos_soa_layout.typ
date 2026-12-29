#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (17.2, 7.6), radius: 0.16, fill: grey.lighten(45%), stroke: 0.85pt + ink.lighten(35%))
  content((8.6, 7.08), anchor: "center",
    text(fill: ink)[单字段扫描（仅读粒子质量 `m`）下的 64 B 缓存行与向量加载对比])

  let sx = 0.55
  let cw = 1.12

  content((sx, 6.32), anchor: "west", small(text(fill: bad)[结构体数组 AoS]))
  let aos_lbls = (`x0`, `y0`, `z0`, `m0`, `x1`, `y1`, `z1`, `m1`)
  for i in range(8) {
    let hot = (i == 3) or (i == 7)
    let fc = if hot { bad.lighten(58%) } else { white }
    let sc = if hot { bad } else { ink.lighten(35%) }
    rect((sx + i * cw, 5.10), (sx + (i + 1) * cw, 5.95), fill: fc, stroke: 0.75pt + sc)
    content((sx + (i + 0.5) * cw, 5.52), anchor: "center", small(aos_lbls.at(i)))
  }
  box_node(draw, (10.0, 4.98), (16.7, 6.08),
    tiny[6 个冷字段陪跑，有效载荷 25% \ 被迫退回跨步收集指令 `VGATHERDPD`],
    bg: bad.lighten(92%), c: bad)

  content((sx, 4.35), anchor: "west", small(text(fill: okcol)[数组结构体 SoA]))
  let soa_lbls = (`m0`, `m1`, `m2`, `m3`, `m4`, `m5`, `m6`, `m7`)
  for i in range(8) {
    rect((sx + i * cw, 3.13), (sx + (i + 1) * cw, 3.98),
      fill: okcol.lighten(62%), stroke: 0.75pt + okcol)
    content((sx + (i + 0.5) * cw, 3.55), anchor: "center", small(soa_lbls.at(i)))
  }
  box_node(draw, (10.0, 3.01), (16.7, 4.11),
    tiny[同名热字段紧排，有效载荷 100% \ 单条 512 位连续 SIMD 指令满载],
    bg: okcol.lighten(90%), c: okcol)

  content((sx, 2.38), anchor: "west", small(text(fill: accent)[混合分块 AoSoA（按向量宽 $V = 8$ 分组）]))
  let blk_lbls = (`x[0..7]`, `y[0..7]`, `z[0..7]`, `m[0..7]`)
  let bw = 2 * cw
  for b in range(4) {
    let hot = (b == 3)
    let fc = if hot { accent.lighten(60%) } else { white }
    let sc = if hot { accent } else { ink.lighten(35%) }
    rect((sx + b * bw, 0.78), (sx + (b + 1) * bw, 1.98), fill: fc, stroke: 0.75pt + sc)
    content((sx + (b + 0.5) * bw, 1.38), anchor: "center",
      tiny[#blk_lbls.at(b) \ 64 B 整行])
  }
  box_node(draw, (10.0, 0.78), (16.7, 1.98),
    tiny[每个字段块恰占 64 B 供连续向量加载 \ 同组多字段相邻，收敛在单张 4 KiB 页],
    bg: accent.lighten(90%), c: accent)
})
