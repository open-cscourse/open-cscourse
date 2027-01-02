// Fig 2: Hill-Smith 3C taxonomy & power-of-2 stride conflict thrashing.
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.2

  // Left: 3C ladder
  rect((0.0, 0.75), (6.55, 6.25), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((3.28, 5.90), anchor: "center", text(fill: accent)[*Hill-Smith 3C 缺失分解*])

  unit(draw, (0.35, 4.45), (6.20, 5.50),
    tiny[*1. 无限缓存（同块大小）*\ *强制缺失*（Compulsory）：首次访问块],
    bg: white, c: accent, w: 0.75pt)

  unit(draw, (0.35, 2.85), (6.20, 3.95),
    tiny[*2. 同容量全相联 LRU*\ 增量 = *容量缺失*（Capacity）：超容量],
    bg: white, c: accent, w: 0.75pt)

  unit(draw, (0.35, 1.15), (6.20, 2.35),
    tiny[*3. 目标组相联 LRU*\ 增量 = *冲突缺失*（Conflict）：同组溢出],
    bg: warn.lighten(90%), c: warn, w: 0.8pt)

  line((3.28, 4.45), (3.28, 3.95), stroke: 0.8pt + accent, mark: arrow(accent))
  line((3.28, 2.85), (3.28, 2.35), stroke: 0.8pt + warn, mark: arrow(warn))

  // Right: Stride-512B vs Stride-576B
  let rx = 6.95
  rect((rx, 0.75), (W, 6.25), radius: 0.12, stroke: 0.85pt + ink, fill: grey.lighten(62%))
  content((rx + 3.62, 5.90), anchor: "center", [*8 元素循环扫描（2 KiB 4 路 L1D）*])

  rect((rx + 0.30, 3.45), (W - 0.30, 5.50), radius: 0.10, stroke: 0.8pt + warn, fill: warn.lighten(95%))
  content((rx + 3.62, 5.18), anchor: "center", text(fill: warn)[*步长 512 B（= 8×64 B）：全入 Set 0*])
  for i in range(8) {
    let bx = rx + 0.50 + i * 0.78
    unit(draw, (bx, 4.25), (bx + 0.68, 4.82), tiny[`B#i`], bg: warn.lighten(84%), c: warn, w: 0.65pt)
  }
  content((rx + 3.62, 3.78), anchor: "center",
    tiny[8 块争 4 路 -> *504 冲突缺失（100%）*])

  rect((rx + 0.30, 1.05), (W - 0.30, 3.10), radius: 0.10, stroke: 0.8pt + ok, fill: ok.lighten(94%))
  content((rx + 3.62, 2.78), anchor: "center", text(fill: ok)[*步长 576 B（+64 B 填充）：分散 Set 0..7*])
  for i in range(8) {
    let bx = rx + 0.50 + i * 0.78
    unit(draw, (bx, 1.85), (bx + 0.68, 2.42), tiny[`S#i`], bg: ok.lighten(84%), c: ok, w: 0.65pt)
  }
  content((rx + 3.62, 1.38), anchor: "center",
    tiny[每组仅占 1 路 -> *0 冲突缺失（1.56%）*])

  content((W / 2, 0.28), anchor: "center",
    small[工作集仅 512 B 远小于 2 KiB；加 1 块填充打散组号即可彻底消除冲突])
})
