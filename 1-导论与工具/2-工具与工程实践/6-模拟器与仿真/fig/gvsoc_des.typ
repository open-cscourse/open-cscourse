#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  card(draw, (0.35, 5.45), (3.25, 6.55), [主控核], bg: white, c: ink)
  card(draw, (3.55, 5.45), (6.55, 6.55), [多核计算簇], bg: accent.lighten(91%), c: accent)
  card(draw, (6.85, 5.45), (9.85, 6.55), [异步 DMA 引擎], bg: ok_c.lighten(92%), c: ok_c)

  card(draw, (0.35, 3.95), (9.85, 5.00),
    [片上共享互连总线与多体存储带宽仲裁],
    bg: panel, c: accent)

  line((1.80, 5.45), (1.80, 5.00), stroke: 0.8pt + ink, mark: biarrow(ink))
  line((5.05, 5.45), (5.05, 5.00), stroke: 0.8pt + accent, mark: biarrow(accent))
  line((8.35, 5.45), (8.35, 5.00), stroke: 0.8pt + ok_c, mark: biarrow(ok_c))

  card(draw, (11.15, 3.95), (17.15, 6.55),
    [最小堆离散事件队列\ #v(3pt) #small(text(fill: muted)[按触发时间戳 t 升序弹出\ 零开销跳过中间空闲时钟拍])],
    bg: accent.lighten(92%), c: accent)

  line((9.85, 5.65), (11.15, 5.65), stroke: 0.85pt + accent, mark: arrow(accent))
  content((10.50, 5.95), anchor: "center", small[投递])
  line((11.15, 4.65), (9.85, 4.65), stroke: 0.85pt + bad, mark: arrow(bad))
  content((10.50, 4.30), anchor: "center", small[回调])

  rect((0.35, 0.35), (17.15, 3.45), radius: 0.14, fill: white, stroke: 0.85pt + ink)
  content((1.45, 2.65), anchor: "center", small[计算簇])
  content((1.45, 1.65), anchor: "center", small[共享总线])
  content((1.45, 0.82), anchor: "center", small[虚拟时钟])

  card(draw, (2.65, 2.25), (9.85, 3.08), small[t = 0..28 张量分块乘加运算], bg: accent.lighten(91%), c: accent)
  card(draw, (2.65, 1.25), (11.55, 2.08), small[t = 0..32 DMA 预取占线], bg: ok_c.lighten(91%), c: ok_c)
  card(draw, (11.55, 1.25), (16.45, 2.08), small[t = 32..38 主控读（排队 22 拍）], bg: bad.lighten(93%), c: bad)

  line((2.50, 0.85), (16.80, 0.85), stroke: 0.85pt + ink, mark: arrow(ink))
  for (xp, lbl) in ((2.65, [t=0]), (5.35, [t=10]), (9.85, [t=28]), (11.55, [t=32]), (16.45, [t=38])) {
    line((xp, 0.73), (xp, 0.97), stroke: 0.9pt + bad)
    content((xp, 0.52), anchor: "center", small(text(fill: bad)[#lbl]))
  }
})
