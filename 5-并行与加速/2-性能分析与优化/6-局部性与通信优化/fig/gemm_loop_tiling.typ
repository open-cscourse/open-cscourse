// 5.2.6 矩阵乘循环次序（i-j-k 跨行、i-k-j 连续、bxb 分块）与循环融合局部性机制对比图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let pw = 4.38
  let gap = 0.36
  let W = 3 * pw + 2 * gap  // 13.86 cm

  // --- 面板 1: i-j-k 朴素内积 ---
  let x1 = 0.0
  rect((x1, 1.72), (x1 + pw, 6.46), radius: 0.12, fill: warn.lighten(95%), stroke: 0.85pt + warn)
  content((x1 + pw / 2, 6.14), anchor: "center", small(text(fill: warn)[*`i-j-k` 跨行跳跃（步长 $N$）*]))

  let gx1 = x1 + 0.36
  let gy1 = 3.76
  let cs = 0.44
  content((x1 + pw / 2, gy1 + 4 * cs + 0.24), anchor: "center", tiny[矩阵 $B$ 内层按列跨整行读取])
  for r in range(4) {
    for c in range(4) {
      let fc = if c == 1 { warn.lighten(65%) } else { white }
      rect((gx1 + c * cs, gy1 + (3 - r) * cs), (gx1 + (c + 1) * cs, gy1 + (4 - r) * cs),
        fill: fc, stroke: 0.55pt + ink.lighten(30%))
    }
  }
  line((gx1 + 1.5 * cs, gy1 + 3.75 * cs), (gx1 + 1.5 * cs, gy1 + 0.25 * cs),
    stroke: 1.1pt + warn, mark: arrow(warn))
  content((gx1 + 4 * cs + 0.14, gy1 + 2 * cs), anchor: "west",
    align(left, tiny[相邻步隔 $8 N$ 字节 \ 超出缓存反复缺失]))

  let lx1 = x1 + 0.43
  let ly1 = 2.86
  let lw = 0.44
  content((x1 + pw / 2, ly1 + 0.56), anchor: "center", tiny[`64 B` 缓存行仅用 `8 B`（`12.5%`）])
  for idx in range(8) {
    let fc = if idx == 1 { warn.lighten(55%) } else { grey }
    rect((lx1 + idx * lw, ly1), (lx1 + (idx + 1) * lw, ly1 + 0.34), fill: fc, stroke: 0.5pt + ink)
  }
  content((x1 + pw / 2, 2.22), anchor: "center",
    align(center, tiny[每搬 `64 B` 仅做 `2 FLOP` \ 计算强度 $I approx 1 \/ 32$ FLOP/B]))

  // --- 面板 2: i-k-j 循环交换 ---
  let x2 = pw + gap
  rect((x2, 1.72), (x2 + pw, 6.46), radius: 0.12, fill: accent.lighten(94%), stroke: 0.85pt + accent)
  content((x2 + pw / 2, 6.14), anchor: "center", small(text(fill: accent)[*`i-k-j` 循环交换（步长 $1$）*]))

  let gx2 = x2 + 0.36
  let gy2 = 3.76
  content((x2 + pw / 2, gy2 + 4 * cs + 0.24), anchor: "center", tiny[矩阵 $B$ 与 $C$ 行内连续扫描])
  for r in range(4) {
    for c in range(4) {
      let fc = if r == 1 { accent.lighten(65%) } else { white }
      rect((gx2 + c * cs, gy2 + (3 - r) * cs), (gx2 + (c + 1) * cs, gy2 + (4 - r) * cs),
        fill: fc, stroke: 0.55pt + ink.lighten(30%))
    }
  }
  line((gx2 + 0.25 * cs, gy2 + 2.5 * cs), (gx2 + 3.75 * cs, gy2 + 2.5 * cs),
    stroke: 1.1pt + accent, mark: arrow(accent))
  content((gx2 + 4 * cs + 0.14, gy2 + 2 * cs), anchor: "west",
    align(left, tiny[$a_(i,k)$ 驻寄存器 \ $C$ 单行驻 L1 缓存 \ 流式预取顺畅激活]))

  let lx2 = x2 + 0.43
  content((x2 + pw / 2, ly1 + 0.56), anchor: "center", tiny[`64 B` 缓存行 8 元素全用（`100%`）])
  for idx in range(8) {
    rect((lx2 + idx * lw, ly1), (lx2 + (idx + 1) * lw, ly1 + 0.34),
      fill: accent.lighten(55%), stroke: 0.5pt + ink)
  }
  content((x2 + pw / 2, 2.22), anchor: "center",
    align(center, tiny[每搬 `64 B` 支撑 `16 FLOP` \ 计算强度升至 $I approx 1 \/ 4$ FLOP/B]))

  // --- 面板 3: b x b 缓存分块 ---
  let x3 = 2 * (pw + gap)
  rect((x3, 1.72), (x3 + pw, 6.46), radius: 0.12, fill: okcol.lighten(94%), stroke: 0.85pt + okcol)
  content((x3 + pw / 2, 6.14), anchor: "center", small(text(fill: okcol)[*$b times b$ 缓存分块（复用 $b$ 倍）*]))

  let gx3 = x3 + 0.36
  let gy3 = 3.76
  content((x3 + pw / 2, gy3 + 4 * cs + 0.24), anchor: "center", tiny[三块工作集常驻高速缓存])
  for r in range(4) {
    for c in range(4) {
      let in_tile = (r < 2) and (c < 2)
      let fc = if in_tile { okcol.lighten(62%) } else { white }
      rect((gx3 + c * cs, gy3 + (3 - r) * cs), (gx3 + (c + 1) * cs, gy3 + (4 - r) * cs),
        fill: fc, stroke: 0.55pt + ink.lighten(30%))
    }
  }
  rect((gx3, gy3 + 2 * cs), (gx3 + 2 * cs, gy3 + 4 * cs), stroke: 1.25pt + okcol)
  content((gx3 + 4 * cs + 0.14, gy3 + 2 * cs), anchor: "west",
    align(left, tiny[满足容量约束 \ $3 b^2 times 8 <= M$ \ 片上复用 $b$ 次]))

  unit(draw, (x3 + 0.32, ly1 - 0.04), (x3 + pw - 0.32, ly1 + 0.66),
    tiny[主存流量缩减 $b$ 倍，$I(b) = b \/ 8$],
    bg: okcol.lighten(84%), c: okcol, w: 0.7pt)
  content((x3 + pw / 2, 2.22), anchor: "center",
    align(center, tiny[$b = 128$ 时三块占 `384 KiB` \ $I = 16 > 15.36$ 越过平衡点]))

  // --- 底部横幅: 循环融合省去中间数组往返 ---
  unit(draw, (0, 0.08), (W, 1.44),
    align(center)[*循环融合（Loop Fusion）机制与容量边界*\
      #tiny[合并连续扫描同一大数组的相邻循环，让中间值经寄存器直接传递，省去中间数组落回主存再重读的往返流量 \ 若盲目融合过多独立大数组流，则会超出寄存器数量与缓存组相联度而引发溢出反噬]],
    bg: gold.lighten(93%), c: gold, w: 0.8pt)
})
