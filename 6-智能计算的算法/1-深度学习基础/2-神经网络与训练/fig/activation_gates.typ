#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // Panel 1: Sigmoid saturation
  rect((0.0, 0.25), (5.55, 6.85), radius: 0.14, fill: bad.lighten(96%), stroke: 0.85pt + bad)
  content((2.78, 6.42), anchor: "center", text(fill: bad)[Sigmoid 饱和衰减])

  rect((0.4, 2.55), (5.15, 5.95), radius: 0.10, fill: white, stroke: 0.65pt + ink.lighten(35%))
  line((0.65, 3.05), (4.9, 3.05), stroke: 0.65pt + ink.lighten(30%), mark: arrow(ink))
  line((2.78, 2.8), (2.78, 5.7), stroke: 0.65pt + ink.lighten(30%), mark: arrow(ink))

  let sig_pts = ()
  let dsig_pts = ()
  for k in range(25) {
    let z = -4.0 + k * (8.0 / 24.0)
    let s = 1.0 / (1.0 + calc.exp(-z))
    let ds = s * (1.0 - s)
    let px = 2.78 + z * 0.48
    sig_pts.push((px, 3.05 + s * 2.2))
    dsig_pts.push((px, 3.05 + ds * 2.2))
  }
  line(..sig_pts, stroke: 1.1pt + ink)
  line(..dsig_pts, stroke: (paint: bad, thickness: 1.05pt, dash: "dashed"))
  content((4.15, 5.48), anchor: "center", tiny[$sigma(z)$])
  content((3.95, 3.62), anchor: "center", tiny(text(fill: bad)[$sigma'(z) <= 0.25$]))

  box-node(draw, (0.35, 0.55), (5.2, 2.25),
    tiny[最大导数仅 $0.25$\ 两端饱和归零且非零中心],
    bg: white, c: bad, w: 0.75pt)

  // Panel 2: ReLU & GELU
  rect((6.12, 0.25), (11.68, 6.85), radius: 0.14, fill: accent.lighten(96%), stroke: 0.85pt + accent)
  content((8.9, 6.42), anchor: "center", text(fill: accent)[ReLU 与平滑 GELU])

  rect((6.52, 2.55), (11.28, 5.95), radius: 0.10, fill: white, stroke: 0.65pt + ink.lighten(35%))
  line((6.78, 3.35), (11.05, 3.35), stroke: 0.65pt + ink.lighten(30%), mark: arrow(ink))
  line((8.9, 2.8), (8.9, 5.7), stroke: 0.65pt + ink.lighten(30%), mark: arrow(ink))

  line((6.95, 3.35), (8.9, 3.35), (10.75, 5.2), stroke: (paint: ink, thickness: 0.95pt, dash: "dashed"))
  let gelu_pts = ()
  for k in range(25) {
    let z = -2.4 + k * (4.6 / 24.0)
    let phi = 1.0 / (1.0 + calc.exp(-1.702 * z))
    let g = z * phi
    gelu_pts.push((8.9 + z * 0.80, 3.35 + g * 0.82))
  }
  line(..gelu_pts, stroke: 1.15pt + accent)
  content((10.35, 5.5), anchor: "center", tiny(text(fill: accent)[GELU]))
  content((7.65, 3.72), anchor: "center", tiny[ReLU])

  box-node(draw, (6.47, 0.55), (11.33, 2.25),
    tiny[正半轴导数近 $1$ 消除饱和\ GELU 零点平滑保留负区微梯度],
    bg: white, c: accent, w: 0.75pt)

  // Panel 3: SwiGLU dual-branch gating
  rect((12.25, 0.25), (17.8, 6.85), radius: 0.14, fill: grey.lighten(55%), stroke: 0.85pt + ink)
  content((15.02, 6.42), anchor: "center", [SwiGLU 双分支门控])

  box-node(draw, (14.12, 5.2), (15.92, 5.88), tiny[输入 $x$], bg: white, c: ink, w: 0.75pt)
  box-node(draw, (12.55, 3.85), (14.8, 4.65), tiny[内容 $x W$], bg: white, c: ink, w: 0.75pt)
  box-node(draw, (15.2, 3.85), (17.5, 4.65), tiny[门控 $"SiLU"(x V)$], bg: accent.lighten(90%), c: accent, w: 0.8pt)

  line((14.65, 5.2), (13.7, 4.65), stroke: 0.8pt + ink, mark: arrow(ink))
  line((15.4, 5.2), (16.35, 4.65), stroke: 0.8pt + accent, mark: arrow(accent))

  circle((15.02, 3.05), radius: 0.28, fill: white, stroke: 0.9pt + accent)
  content((15.02, 3.05), anchor: "center", small[$dot.o$])
  line((13.7, 3.85), (14.78, 3.2), stroke: 0.8pt + ink, mark: arrow(ink))
  line((16.35, 3.85), (15.26, 3.2), stroke: 0.8pt + accent, mark: arrow(accent))

  box-node(draw, (12.6, 0.55), (17.45, 2.25),
    tiny[双路线性投影并行计算\ 乘法门动态调节通道导通率],
    bg: white, c: ink, w: 0.75pt)
})
