// 7.4.1 屋顶线模型两类算子瓶颈与三条开发路线对照图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左框：双对数屋顶线模型 (x: 0 .. 8.05, y: 0 .. 5.85)
  rect((0, 0), (8.05, 5.85), radius: 0.10, fill: white, stroke: 0.8pt + ink)
  content((4.02, 5.52), anchor: "center", small[*屋顶线（Roofline）模型与两类瓶颈主攻方向*])

  let ox = 1.12
  let oy = 0.95
  let ax_w = 6.45
  let ax_h = 3.95
  let rx = 4.25
  let ry = 4.25

  rect((ox, oy), (rx, ry), fill: warn.lighten(93%), stroke: none)
  rect((rx, oy), (ox + ax_w, ry), fill: accent.lighten(92%), stroke: none)

  line((ox, oy + 0.45), (rx, ry), stroke: 1.8pt + warn)
  line((rx, ry), (ox + ax_w - 0.15, ry), stroke: 1.8pt + accent)
  line((rx, oy), (rx, ry), stroke: (paint: ink, thickness: 0.75pt, dash: "dashed"))

  line((ox, oy), (ox + ax_w, oy), stroke: 0.85pt + ink, mark: arrow(ink))
  line((ox, oy), (ox, oy + ax_h), stroke: 0.85pt + ink, mark: arrow(ink))

  content((ox + ax_w / 2, 0.36), anchor: "center", tiny[算术强度 $I$（每字节片外访存承载的浮点运算次数，对数刻度）])
  content((0.54, oy + ax_h / 2), anchor: "center", align(center, tiny[可达\ 算力\ 吞吐\ （对数）]))

  circle((rx, ry), radius: 0.08, fill: ink, stroke: none)
  content((rx, ry + 0.34), anchor: "center", tiny[*平衡拐点* $I_"ridge" = Pi_"peak" \/ B_"peak"$])
  content((ox + 4.90, ry + 0.30), anchor: "center", tiny(text(fill: accent)[*算力屋顶* $Pi_"peak"$]))
  content((ox + 1.15, oy + 2.28), anchor: "center", align(center, tiny(text(fill: warn)[*带宽斜坡屋顶*\ $I times B_"peak"$])))

  circle((ox + 0.82, oy + 0.85), radius: 0.07, fill: warn, stroke: none)
  line((ox + 0.82, oy + 0.92), (ox + 0.82, oy + 1.40), stroke: 0.8pt + warn, mark: arrow(warn))
  line((ox + 0.90, oy + 0.85), (ox + 1.80, oy + 1.55), stroke: 0.8pt + warn, mark: arrow(warn))
  content((ox + 1.58, oy + 0.52), anchor: "center", tiny(text(fill: warn)[向量加、归一化、单步解码]))
  content((ox + 1.58, oy + 2.86), anchor: "center", align(center, tiny(text(fill: warn)[*访存受限区*（$I < I_"ridge"$）\ 向量化合并访存逼近斜坡\ 算子片上融合向右推高 $I$])))

  circle((rx + 1.50, oy + 1.85), radius: 0.07, fill: accent, stroke: none)
  line((rx + 1.50, oy + 1.94), (rx + 1.50, ry - 0.10), stroke: 0.9pt + accent, mark: arrow(accent))
  content((rx + 1.58, oy + 1.52), anchor: "center", tiny(text(fill: accent)[大矩阵乘、二维卷积]))
  content((rx + 1.62, oy + 0.72), anchor: "center", align(center, tiny(text(fill: accent)[*计算受限区*（$I > I_"ridge"$）\ 多级分块锁住高复用率\ 张量化与双缓冲冲刺 $Pi_"peak"$])))

  // 右框：三条开发路线选型阶梯 (x: 8.32 .. 13.92, width = 5.60)
  rect((8.32, 0), (13.92, 5.85), radius: 0.10, fill: grey.lighten(55%), stroke: 0.8pt + ink)
  content((11.12, 5.52), anchor: "center", small[*算子开发三条工程路线选型阶梯*])

  unit(draw, (8.58, 3.88), (13.66, 5.15),
    align(center)[*路线一 调用成熟算子库*\
      #tiny[cuBLAS、cuDNN、CANN、CUTLASS\ 标准矩阵乘与卷积直达九成屋顶]],
    bg: okcol.lighten(90%), c: okcol, w: 0.85pt)

  line((11.12, 3.88), (11.12, 3.48), stroke: 0.8pt + ink, mark: arrow(ink))
  content((11.26, 3.68), anchor: "west", micro[细粒度组合产生显存往返])

  unit(draw, (8.58, 2.15), (13.66, 3.45),
    align(center)[*路线二 编译器自动融合*\
      #tiny[TorchInductor、TVM、XLA 生成\ 低成本融合逐点激活与简单归约]],
    new: true, w: 0.85pt)

  line((11.12, 2.15), (11.12, 1.75), stroke: 0.8pt + ink, mark: arrow(ink))
  content((11.26, 1.95), anchor: "west", micro[确认为热点且需代数重排])

  unit(draw, (8.58, 0.28), (13.66, 1.72),
    align(center)[*路线三 手写定制核函数*\
      #tiny[先用 Triton、TileLang 快速原型\ 核心底座再下沉 CUDA 或 Ascend C]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)
})
