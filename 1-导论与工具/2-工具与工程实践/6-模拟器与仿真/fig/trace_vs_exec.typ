#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0.35, 3.55), (17.15, 6.45), radius: 0.14, fill: panel, stroke: 0.85pt + ink)
  content((8.75, 6.05), anchor: "center", [踪迹驱动模拟：离线录制与单向回放])

  card(draw, (0.85, 4.30), (5.35, 5.55), [高速功能模拟器], bg: white, c: ink)
  card(draw, (6.40, 4.30), (11.10, 5.55), [固定指令访存踪迹], bg: white, c: muted)
  card(draw, (12.15, 4.30), (16.65, 5.55), [缓存与分支评估器], bg: white, c: ink)

  line((5.35, 4.92), (6.40, 4.92), stroke: 0.9pt + ink, mark: arrow(ink))
  line((11.10, 4.92), (12.15, 4.92), stroke: 0.9pt + ink, mark: arrow(ink))
  content((8.75, 3.88), anchor: "center", small(text(fill: bad)[缺失错误路径投机访存污染与多核锁竞争次序反馈]))

  rect((0.35, 0.35), (17.15, 3.15), radius: 0.14, fill: accent.lighten(95%), stroke: 0.9pt + accent)
  content((8.75, 2.75), anchor: "center", text(fill: accent)[执行驱动模拟：功能与微架构时序闭环耦合（gem5）])

  card(draw, (0.85, 0.80), (6.15, 2.25),
    [指令功能执行\ #small(text(fill: muted)[含分支推测错路径取指])],
    bg: white, c: accent)

  card(draw, (11.15, 0.80), (16.65, 2.25),
    [乱序流水、缓存与互连\ #small(text(fill: muted)[逐拍计算争用与未命中])],
    bg: white, c: accent)

  line((6.15, 1.82), (11.15, 1.82), stroke: 0.9pt + accent, mark: arrow(accent))
  content((8.65, 2.12), anchor: "center", small(text(fill: accent)[在线投机访存请求]))

  line((11.15, 1.18), (6.15, 1.18), stroke: 0.9pt + bad, mark: arrow(bad))
  content((8.65, 0.82), anchor: "center", small(text(fill: bad)[停顿与错路径冲刷反馈]))
})
