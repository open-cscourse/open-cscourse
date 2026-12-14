// 第 0 步：网格、线程块、线程这三级各落在硬件的哪一层上。蓝色是程序写得出来的东西，
// 灰色是硬件自己的划分：线程束在 CUDA 的语言里没有名字，却是调度与访存的单位。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左：网格
  content((1.1, 3.45), anchor: "south", small[网格 `gridDim` 4×4])
  for r in range(4) {
    for c in range(4) {
      let on = r == 3 and c < 2
      rect((c * 0.55, 2.85 - r * 0.55), (c * 0.55 + 0.46, 2.85 - r * 0.55 + 0.46),
        stroke: 0.5pt + if on { accent } else { ink }, radius: 0.04,
        fill: if on { accent.lighten(75%) } else { grey })
      content((c * 0.55 + 0.23, 2.85 - r * 0.55 + 0.23), tiny[#(r * 4 + c)])
    }
  }
  content((1.1, 0.5), anchor: "north", tiny[块与块之间没有次序，\ 调度器按资源一批批放上去])
  line((2.5, 1.9), (3.05, 1.9), stroke: 0.9pt + ink, mark: arrow(ink))

  // 中：一个线程块切成 32 条线程束
  content((5.0, 3.45), anchor: "south", small[线程块 `blockDim` 32×32])
  for w in range(8) {
    let y = 2.85 - w * 0.3
    rect((3.3, y), (6.7, y + 0.26), stroke: 0.4pt + accent.darken(10%),
      fill: accent.lighten(if w == 0 { 62% } else { 86% }))
    content((6.85, y + 0.13), anchor: "west", tiny[#if w < 7 { [束 #w] } else { […束 31] }])
  }
  for (i, l) in ((0, 0), (1, 1), (2, 2), (4.5, 30), (5.5, 31)) {
    content((3.5 + i * 0.55, 2.98), tiny[#l])
  }
  content((5.0, 0.5), anchor: "north", tiny[`threadIdx.x` 最快，每 32 条线程切成一束；\ 块内靠共享存储与 `__syncthreads()` 协作])
  line((7.6, 1.9), (8.15, 1.9), stroke: 0.9pt + ink, mark: arrow(ink))

  // 右：一个流多处理器的资源
  content((10.6, 3.45), anchor: "south", small[一个流多处理器])
  rect((8.4, 0.62), (12.8, 3.3), stroke: 1pt + ink, radius: 0.08, fill: white)
  for i in range(64) {
    let c = calc.quo(i, 16)
    let r = calc.rem(i, 16)
    rect((8.6 + c * 0.22, 2.95 - r * 0.13), (8.6 + c * 0.22 + 0.18, 2.95 - r * 0.13 + 0.11),
      stroke: 0.3pt + accent.darken(10%),
      fill: accent.lighten(if c < 2 { 62% } else { 86% }))
  }
  content((9.04, 0.95), anchor: "north", tiny[64 个线程束槽位])
  unit(draw, (9.75, 2.5), (12.6, 2.95), tiny[共享存储 32 KB，按块划分], new: true)
  unit(draw, (9.75, 1.9), (12.6, 2.35), tiny[屏障，一块一个])
  unit(draw, (9.75, 1.3), (12.6, 1.75), tiny[访存端口与合并器，全块共用])
  content((11.2, 1.15), anchor: "north", tiny[三者里最紧的一个\ 决定同时驻留几个块])
})
