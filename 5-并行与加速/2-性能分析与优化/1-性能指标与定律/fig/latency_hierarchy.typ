// 5.2.1 现代计算机与数据中心跨九个数量级的延迟阶梯与人类时间换算图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.10

  // 顶部表头
  rect((0, 6.20), (W, 6.82), radius: 0.08, fill: accent.lighten(88%), stroke: 0.8pt + accent)
  content((1.95, 6.51), anchor: "center", small[*系统层级与典型操作*])
  content((6.55, 6.51), anchor: "center", small[*对数延迟量级条（log10 纳秒刻度）*])
  content((10.65, 6.51), anchor: "center", small[*物理延迟*])
  content((12.75, 6.51), anchor: "center", small[*放大三十亿倍*])

  // log10(ns) 从 -0.5 到 8.5 映射到 x in [4.05, 9.45] (宽 5.40 cm -> 每数量级 0.60 cm)
  let x0 = 4.05
  let scale = 0.60
  let mapx(logv) = x0 + (logv + 0.5) * scale

  // 背景网格线 (1 ns, 1 us, 1 ms, 100 ms)
  for (lv, lab) in ((0.0, [1 ns]), (3.0, [1 us]), (6.0, [1 ms]), (8.0, [100 ms])) {
    let gx = mapx(lv)
    line((gx, 0.45), (gx, 6.15), stroke: (paint: ink.lighten(70%), thickness: 0.55pt, dash: "dashed"))
    content((gx, 0.22), anchor: "center", tiny(text(fill: ink.lighten(25%))[#lab]))
  }

  let rows = (
    ([3 GHz 时钟与寄存器], -0.48, [0.33 ns], [1 秒], accent),
    ([一级数据缓存 L1 命中], 0.12, [1.3 ns], [4 秒], accent),
    ([二级缓存 L2 命中], 0.60, [4.0 ns], [12 秒], accent),
    ([分支预测失误冲刷], 0.70, [5.0 ns], [15 秒], accent.darken(10%)),
    ([三级共享缓存 L3 命中], 1.18, [15 ns], [45 秒], accent.darken(15%)),
    ([本地主存 DRAM 访问], 1.90, [80 ns], [4 分钟], okcol),
    ([同机架 RDMA 单边读], 3.30, [2 us], [1.7 小时], gold),
    ([本地 NVMe 固态盘随机读], 4.40, [25 us], [20.8 小时], gold),
    ([同数据中心 TCP 往返], 5.18, [150 us], [5.2 天], warn),
    ([跨大洋广域网光纤往返], 8.18, [150 ms], [14.3 年], warn.darken(15%)),
  )

  for (idx, r) in rows.enumerate() {
    let y = 5.82 - idx * 0.56
    let (name, lv, phys, hum, col) = r
    if calc.rem(idx, 2) == 1 {
      rect((0, y - 0.24), (W, y + 0.24), fill: grey.lighten(45%), stroke: none)
    }
    content((0.18, y), anchor: "west", tiny[#name])
    let bx = mapx(lv)
    rect((x0, y - 0.13), (bx, y + 0.13), radius: 0.04, fill: col.lighten(25%), stroke: 0.65pt + col)
    content((10.65, y), anchor: "center", tiny[*#phys*])
    content((12.75, y), anchor: "center", tiny(text(fill: col.darken(10%))[*#hum*]))
  }

  // 外边框与物理边界分隔线
  rect((0, 0.45), (W, 6.20), radius: 0.06, fill: none, stroke: 0.75pt + ink.lighten(35%))
  // 片上 SRAM 与板级 DRAM 分界 (idx 4 与 5 之间: y = 5.82 - 4.5*0.56 = 3.30)
  line((0, 3.30), (W, 3.30), stroke: (paint: okcol, thickness: 0.7pt, dash: "dotted"))
  // 板级内存与外设网络分界 (idx 5 与 6 之间: y = 2.74)
  line((0, 2.74), (W, 2.74), stroke: (paint: gold, thickness: 0.7pt, dash: "dotted"))
})
