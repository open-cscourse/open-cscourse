// 图级层省下的两笔账。左侧对比未融合 4 次核函数启动（320 MiB 片外流量）与纵向尾声融合
//（128 MiB 片外流量）及跨核成环死锁红线；右侧展示 6 个瞬态张量按体积降序静态偏移装箱。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左栏外框（宽 6.45 cm，内框宽 6.05 cm，tiny 每行不超过 26 字）
  rect((0.0, 0.0), (6.45, 5.4), radius: 0.12, stroke: 0.8pt + ink, fill: luma(250))
  content((3.22, 5.13), text(size: 6.5pt, weight: "bold")[
    纵向尾声融合省 192 MiB 往返（4096 阶半精度矩阵 32 MiB）
  ])

  unit(draw, (0.2, 3.66), (6.25, 4.8), align(center)[
    #text(weight: "bold", fill: warn)[逐算子独立启动 4 次（片外总流量约 320 MiB）]\
    #tiny[矩阵乘 96 MiB → 偏置加 64 → 激活 64 → 残差加 96 MiB]\
    #tiny[三张 32 MiB 中间矩阵落回显存再重读，后三步占流量七成]
  ], bad: true, bg: white)

  unit(draw, (0.2, 2.2), (6.25, 3.4), align(center)[
    #text(weight: "bold", fill: accent)[纵向尾声融合启动 1 次（片外总流量约 128 MiB）]\
    #tiny[读左矩阵、右矩阵与残差各 32 MiB，写出最终结果 32 MiB]\
    #tiny[片上累加器原地完成后处理，一次乘加不省却抹平三次往返]
  ], new: true, bg: white)

  unit(draw, (0.2, 0.2), (6.25, 1.94), align(center)[
    #text(weight: "bold")[成环死锁红线与前奏反量化融合]\
    #tiny[跨越外部卷积强行合并上下游单射节点会造出死锁有向环]\
    #tiny[编译器借后支配树核验分支收拢；4 比特权重前奏反量化]\
    #tiny[把每参数片外流量从独立两步的 4.5 B 压至约 0.5 B]
  ], bg: grey)

  // 右栏外框（6.7 .. 13.4，宽 6.7 cm）
  rect((6.7, 0.0), (13.4, 5.4), radius: 0.12, stroke: 0.8pt + accent, fill: accent.lighten(97%))
  content((10.05, 5.13), text(size: 6.5pt, weight: "bold", fill: accent)[
    按体积降序静态偏移装箱（独立 64 MiB → 下界 36 MiB）
  ])

  let x0 = 7.55
  let y0 = 0.78
  let sx = 0.88
  let sy = 0.074

  let blk(b, d, off, sz, lab, col) = {
    let xa = x0 + b * sx
    let xb = x0 + (d + 1) * sx - 0.04
    let ya = y0 + off * sy
    let yb = y0 + (off + sz) * sy
    rect((xa, ya), (xb, yb), fill: col, stroke: 0.65pt + ink, radius: 0.05)
    content(((xa + xb) / 2, (ya + yb) / 2), tiny(lab))
  }

  blk(3, 4, 0, 16, [T3 (16M)], accent.lighten(62%))
  blk(1, 2, 0, 12, [T1 (12M)], accent.lighten(82%))
  blk(5, 5, 0, 8, [T5 (8)], grey)
  blk(2, 3, 16, 12, [T2 (12M)], accent.lighten(72%))
  blk(4, 5, 16, 8, [T4 (8M)], accent.lighten(86%))
  blk(0, 4, 28, 8, [T0 (8 MiB 跨分支残差)], luma(222))

  line((x0, y0 + 36 * sy), (x0 + 6 * sx, y0 + 36 * sy),
    stroke: (paint: accent, thickness: 0.9pt, dash: "dashed"))
  content((x0 + 6 * sx, y0 + 36 * sy + 0.06), anchor: "south-east",
    tiny(text(fill: accent, weight: "bold")[体积降序装箱峰值 36 MiB]))

  line((x0, y0 + 48 * sy), (x0 + 6 * sx, y0 + 48 * sy),
    stroke: (paint: warn, thickness: 0.75pt, dash: "dotted"))
  content((x0 + 6 * sx, y0 + 48 * sy + 0.05), anchor: "south-east",
    tiny(text(fill: warn)[按时间序适配受窄空隙限制停在 48 MiB]))

  line((x0, y0), (x0 + 6.12 * sx, y0), stroke: 0.8pt + ink, mark: arrow(ink))
  line((x0, y0), (x0, y0 + 50 * sy), stroke: 0.8pt + ink, mark: arrow(ink))
  for t in range(6) {
    content((x0 + (t + 0.5) * sx, y0 - 0.19), tiny[步 #t])
  }
  for m in (0, 16, 28, 36, 48) {
    line((x0 - 0.08, y0 + m * sy), (x0, y0 + m * sy), stroke: 0.6pt + ink)
    content((x0 - 0.12, y0 + m * sy), anchor: "east", tiny[#m])
  }
  content((x0 + 3.0 * sx, 0.22), tiny[拓扑执行步（存活区间不重叠即可共享物理地址段）])
})
