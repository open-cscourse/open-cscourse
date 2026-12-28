// 逐张量、逐词元配合逐通道、以及逐分组三种量化粒度的缩放因子网格与矩阵乘硬件兼容性对比图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let cw = 4.48
  let gap = 0.35
  let W = 3 * cw + 2 * gap  // 14.14 cm

  // 三个面板外框
  let titles = (
    ([*逐张量粒度（Per-Tensor）*], ink, false),
    ([*逐词元激活 + 逐通道权重*], accent, true),
    ([*逐分组粒度（Per-Group）*], accent, true),
  )

  for i in range(3) {
    let x = i * (cw + gap)
    let (ttl, col, hi) = titles.at(i)
    rect((x, 0.68), (x + cw, 5.65), radius: 0.12, stroke: 0.85pt + col,
      fill: if hi { accent.lighten(96%) } else { grey.lighten(55%) })
    content((x + cw / 2, 5.32), anchor: "center", text(fill: col)[#ttl])
  }

  // 面板 0：逐张量 4x4 同色网格 + 单一 s
  let gx0 = 0.75
  let gy = 3.44
  let cs = 0.40
  for r in range(4) {
    for c in range(4) {
      rect((gx0 + c * cs, gy + r * cs), (gx0 + (c + 1) * cs, gy + (r + 1) * cs),
        fill: grey, stroke: 0.6pt + ink)
    }
  }
  content((gx0 + 2 * cs, gy - 0.22), anchor: "center", tiny[张量 $W in RR^(N times K)$])
  unit(draw, (2.82, gy + 0.45), (3.85, gy + 1.25), tiny[*单一*\ *步长 $s$*], bg: warn.lighten(88%), c: warn, w: 0.75pt)
  line((gx0 + 4 * cs + 0.08, gy + 2 * cs), (2.78, gy + 2 * cs), stroke: 0.75pt + warn, mark: arrow(warn))

  unit(draw, (0.22, 0.84), (cw - 0.22, 2.94),
    tiny[*开销与硬件特性*\ 整个张量仅存 1 个缩放因子\ 硬件整数乘累加最简单\ *精度短板*\ 单通道大值会撑大全局步长 $s$\ 低比特下各通道精度严重受损],
    bg: white, c: ink, w: 0.75pt)

  // 面板 1：激活逐行（逐词元）+ 权重逐输出通道（缩放因子提至求和号外）
  let x1 = 1 * (cw + gap)
  let row_cols = (accent.lighten(82%), accent.lighten(62%), gold.lighten(78%), accent.lighten(45%))
  let gx1 = x1 + 0.55
  for r in range(4) {
    for c in range(4) {
      rect((gx1 + c * cs, gy + r * cs), (gx1 + (c + 1) * cs, gy + (r + 1) * cs),
        fill: row_cols.at(r), stroke: 0.6pt + ink)
    }
    // 右侧每行独立缩放因子 s_j
    rect((gx1 + 4 * cs + 0.32, gy + r * cs + 0.04), (gx1 + 4 * cs + 1.18, gy + (r + 1) * cs - 0.04),
      radius: 0.05, fill: row_cols.at(r), stroke: 0.6pt + accent)
    content((gx1 + 4 * cs + 0.75, gy + (r + 0.5) * cs), anchor: "center", tiny[$s_(#(4 - r))^W$])
  }
  content((gx1 + 2 * cs, gy - 0.22), anchor: "center", tiny[沿归约维 $K$ 共享同一行步长])

  unit(draw, (x1 + 0.22, 0.84), (x1 + cw - 0.22, 2.94),
    tiny[*矩阵乘外积解耦边界*\ $hat(Y)_(i,j) = s_i^X s_j^W sum_(k=1)^K q_(i,k)^X q_(j,k)^W$\ 步长与归约下标 $k$ 无关\ 全程用高速 `INT8` 张量核心累加\ 仅在写回输出前乘一次外积步长],
    bg: white, c: accent, w: 0.8pt)

  // 面板 2：逐分组（沿归约维 K 每 g 列独立一个缩放因子）
  let x2 = 2 * (cw + gap)
  let gx2 = x2 + 0.42
  let grp_cols = (
    (accent.lighten(84%), gold.lighten(80%)),
    (gold.lighten(72%), accent.lighten(60%)),
    (accent.lighten(52%), warn.lighten(82%)),
    (accent.lighten(76%), accent.lighten(42%)),
  )
  for r in range(4) {
    for c in range(4) {
      let gc = if c < 2 { grp_cols.at(r).at(0) } else { grp_cols.at(r).at(1) }
      rect((gx2 + c * cs, gy + r * cs), (gx2 + (c + 1) * cs, gy + (r + 1) * cs),
        fill: gc, stroke: 0.6pt + ink)
    }
    // 组分割粗线
    line((gx2 + 2 * cs, gy), (gx2 + 2 * cs, gy + 4 * cs), stroke: 1.2pt + warn)
  }
  content((gx2 + 2 * cs, gy - 0.22), anchor: "center", tiny[归约维按 `group_size` 切块])
  unit(draw, (gx2 + 4 * cs + 0.22, gy + 0.08), (x2 + cw - 0.25, gy + 1.54),
    tiny[*每组独立*\ $s_(j, 1), s_(j, 2)$\ 精细包络\ 局部极值],
    bg: white, c: gold, w: 0.75pt)

  unit(draw, (x2 + 0.22, 0.84), (x2 + cw - 0.22, 2.94),
    tiny[*超低比特主流方案*\ 每 32 至 128 个连续元素存 1 个步长\ 大幅压低 4 比特量化重构误差\ 需在寄存器解包反量化或在\ 二级累加器中按组缩放分段求和],
    bg: white, c: accent, w: 0.8pt)

  content((W / 2, 0.22), anchor: "center",
    small[步长能否跨越内积求和号 $sum_k$ 外提，决定了量化方案能否直接映射为单次整数矩阵乘指令])
})
