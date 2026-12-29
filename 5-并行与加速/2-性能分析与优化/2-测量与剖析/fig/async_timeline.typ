// Multi-lane asynchronous timeline across CPU host, PCIe DMA, GPU compute, and collective communication.
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  let lanes = (
    (5.55, 6.70, [CPU 主机线程]),
    (4.10, 5.20, [PCIe DMA 流]),
    (2.65, 3.75, [设备计算流]),
    (1.25, 2.35, [集合通信流]),
  )

  for (y1, y2, lbl) in lanes {
    box_node(draw, (0.10, y1), (2.45, y2), tiny[#lbl], bg: panel, c: ink.lighten(30%), r: 0.08)
    rect((2.65, y1), (16.70, y2), radius: 0.08, fill: panel.lighten(30%), stroke: 0.55pt + ink.lighten(60%))
  }

  box_node(draw, (2.78, 5.68), (3.88, 6.57), tiny[发 `K1`], bg: white, c: ink, r: 0.06)
  box_node(draw, (3.25, 2.77), (4.35, 3.63), tiny[`K1`], bg: accent.lighten(86%), c: accent, r: 0.06)
  line((3.35, 5.68), (3.65, 3.66), stroke: 0.75pt + accent, mark: arrow(accent))

  box_node(draw, (3.98, 5.68), (6.22, 6.57), tiny[Python 分派慢], bg: bad.lighten(90%), c: bad, r: 0.06)
  box_node(draw, (5.85, 2.77), (6.95, 3.63), tiny[`K2`], bg: accent.lighten(86%), c: accent, r: 0.06)
  line((5.65, 5.68), (6.15, 3.66), stroke: 0.75pt + accent, mark: arrow(accent))

  line((4.40, 3.20), (5.80, 3.20), stroke: 0.85pt + bad, mark: biarrow(bad))
  content((5.10, 3.92), anchor: "center", tiny(text(fill: bad)[发射气泡]))

  box_node(draw, (6.32, 5.68), (7.42, 6.57), tiny[发 `B1`], bg: white, c: ink, r: 0.06)
  box_node(draw, (7.12, 2.77), (9.15, 3.63), tiny[`B1` 反向], bg: accent.lighten(86%), c: accent, r: 0.06)
  line((6.87, 5.68), (7.40, 3.66), stroke: 0.75pt + accent, mark: arrow(accent))

  box_node(draw, (7.52, 5.68), (9.50, 6.57), tiny[`.item()`\ 阻塞], bg: bad.lighten(90%), c: bad, r: 0.06)
  line((9.15, 3.66), (9.15, 5.65), stroke: 0.8pt + bad, mark: arrow(bad))

  box_node(draw, (9.60, 5.68), (10.70, 6.57), tiny[发 `B2`], bg: white, c: ink, r: 0.06)
  line((9.20, 3.20), (10.45, 3.20), stroke: 0.85pt + bad, mark: biarrow(bad))
  content((9.82, 3.92), anchor: "center", tiny(text(fill: bad)[同步空窗]))

  box_node(draw, (10.50, 2.77), (14.20, 3.63), tiny[`B2` 底层反向核函数], bg: accent.lighten(86%), c: accent, r: 0.06)
  line((10.15, 5.68), (10.75, 3.66), stroke: 0.75pt + accent, mark: arrow(accent))

  box_node(draw, (10.85, 4.22), (14.05, 5.08), tiny[锁页异步 H2D 预取], bg: ok.lighten(90%), c: ok, r: 0.06)
  box_node(draw, (11.00, 1.37), (16.50, 2.23), tiny[All-Reduce 跨卡梯度归约], bg: ok.lighten(88%), c: ok, r: 0.06)

  line((11.00, 0.80), (14.20, 0.80), stroke: 0.9pt + ok, mark: biarrow(ok))
  content((12.60, 0.42), anchor: "center", tiny(text(fill: ok)[计算通信重叠区]))

  line((14.28, 0.80), (16.50, 0.80), stroke: 0.9pt + bad, mark: biarrow(bad))
  content((15.39, 0.42), anchor: "center", tiny(text(fill: bad)[暴露关键路径]))
})
