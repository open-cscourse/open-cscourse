// Fig 5: Quantitative L1 miss rate & L1+L2 AMAT comparison across workloads.
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.4

  content((W / 2, 6.65), anchor: "center",
    text(fill: accent)[*L1D（2 KiB）+ L2（16 KiB）实测缺失率与两级 AMAT*])

  let lx = 3.45
  let lw = 4.10
  let rx = 9.10
  let rw = 4.10

  content((lx + lw / 2, 6.12), anchor: "center", small[*L1 缺失率（%）*])
  content((rx + rw / 2, 6.12), anchor: "center", small[*两级 AMAT（周期）*])

  line((lx, 0.95), (lx, 5.85), stroke: 0.7pt + ink)
  line((rx, 0.95), (rx, 5.85), stroke: 0.7pt + ink)

  let items = (
    ("列优先 64×64", 100.00, "100.0%", 116.00, "116.0", warn),
    ("行优先 64×64", 12.50, "12.5%", 18.00, "18.0", accent),
    ("步长 2048 B", 100.00, "100.0%", 116.00, "116.0", warn),
    ("步长 2112 B 填充", 1.56, "1.56%", 5.75, "5.75", ok),
    ("朴素 GEMM 32", 51.80, "51.8%", 10.78, "10.78", warn),
    ("分块 GEMM B=8", 29.17, "29.2%", 8.02, "8.02", accent),
    ("分块+填充 GEMM", 1.68, "1.68%", 4.79, "4.79", ok),
  )

  for i in range(items.len()) {
    let (lbl, miss, mtxt, amat, atxt, col) = items.at(i)
    let y = 5.45 - i * 0.68

    content((lx - 0.18, y), anchor: "east", tiny[#lbl])

    let mw = calc.max(0.08, (miss / 100.0) * lw)
    rect((lx, y - 0.20), (lx + mw, y + 0.20), fill: col.lighten(30%), stroke: 0.6pt + col)
    content((lx + mw + 0.12, y), anchor: "west", tiny[#mtxt])

    let aw = calc.max(0.14, (amat / 120.0) * rw)
    rect((rx, y - 0.20), (rx + aw, y + 0.20), fill: col.lighten(30%), stroke: 0.6pt + col)
    content((rx + aw + 0.12, y), anchor: "west", tiny[#atxt])
  }

  content((lx, 0.72), anchor: "center", tiny[0%])
  content((lx + lw, 0.72), anchor: "center", tiny[100%])
  content((rx, 0.72), anchor: "center", tiny[0])
  content((rx + rw, 0.72), anchor: "center", tiny[120 周期])

  content((W / 2, 0.24), anchor: "center",
    small[优化后遍历 AMAT 降 6.4×，步长降 20.2×，GEMM 逼近 4 周期 L1 下界])
})
