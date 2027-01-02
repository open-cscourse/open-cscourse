// Fig 4: Naive vs tiled+padded GEMM working-set footprint in 2 KiB L1D.
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.2

  // Left: Naive 32x32 GEMM
  rect((0.0, 0.75), (6.75, 6.25), radius: 0.12, stroke: 0.85pt + warn, fill: warn.lighten(96%))
  content((3.38, 5.90), anchor: "center", text(fill: warn)[*朴素 GEMM（32×32，`i-j-k`）*])

  // Visual matrix A (row stripe) & B (col stripe)
  rect((0.55, 3.85), (3.00, 5.45), radius: 0.08, fill: white, stroke: 0.75pt + ink)
  rect((0.68, 4.88), (2.87, 5.14), fill: accent.lighten(70%), stroke: 0.5pt + accent)
  content((1.78, 4.35), anchor: "center", tiny[*A（8 KiB）*\ 按行扫描])

  rect((3.45, 3.85), (6.20, 5.45), radius: 0.08, fill: warn.lighten(90%), stroke: 0.8pt + warn)
  rect((5.55, 3.96), (5.92, 5.34), fill: warn.lighten(55%), stroke: 0.5pt + warn)
  content((4.48, 4.65), anchor: "center", tiny[*B（8 KiB）*\ 按列跨 256 B\ 32 行刷空 L1])

  unit(draw, (0.55, 1.05), (6.20, 3.45),
    tiny[*工作集远超 2 KiB L1D*\ 容量缺失 *33,536*，冲突 *1,088*\ L1 缺失率 *51.80%*\ 两级 AMAT *10.78 周期*],
    bg: white, c: warn, w: 0.8pt)

  // Right: Tiled (B=8) + Row Padding (+64 B)
  let rx = 7.15
  rect((rx, 0.75), (W, 6.25), radius: 0.12, stroke: 0.85pt + ok, fill: ok.lighten(96%))
  content((rx + 3.52, 5.90), anchor: "center", text(fill: ok)[*分块（8×8）+ 64 B 行填充*])

  unit(draw, (rx + 0.35, 4.05), (rx + 2.25, 5.45),
    tiny[*A 块 8×8*\ 512 B\ 8 缓存行],
    new: true, w: 0.75pt)
  unit(draw, (rx + 2.55, 4.05), (rx + 4.45, 5.45),
    tiny[*B 块 8×8*\ 512 B\ 8 缓存行],
    bg: ok.lighten(85%), c: ok, w: 0.75pt)
  unit(draw, (rx + 4.75, 4.05), (rx + 6.70, 5.45),
    tiny[*C 块 8×8*\ 512 B\ 8 缓存行],
    bg: grey.lighten(30%), c: ink, w: 0.75pt)

  unit(draw, (rx + 0.35, 2.38), (rx + 6.70, 3.72),
    tiny[*1. 分块：工作集 1.5 KiB < 2 KiB*\ 容量缺失降至 *768*（降 43.7×）\ 256 B 行跨度仍致 *20,352* 冲突],
    bg: white, c: accent, w: 0.75pt)

  unit(draw, (rx + 0.35, 1.05), (rx + 6.70, 2.15),
    tiny[*2. 行填充 +64 B（行跨度 320 B）*\ 冲突降至 *84*，L1 缺失 *1.68%*，AMAT *4.79*],
    bg: ok.lighten(88%), c: ok, w: 0.85pt)

  content((W / 2, 0.28), anchor: "center",
    small[先分块压降容量缺失，再靠行填充消除组冲突，L1 缺失率共降 30.9 倍])
})
