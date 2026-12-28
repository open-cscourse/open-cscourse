// 5.2.2 深度学习程序多泳道异构时间线剖析示意图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 13.84

  rect((0, 0.08), (W, 5.95), radius: 0.12, fill: white, stroke: 0.8pt + ink.lighten(30%))
  content((W / 2, 5.65), anchor: "center", small[*深度学习训练步的跨层多泳道时间线剖析（四种典型瓶颈形态）*])

  let lanes = (
    (4.35, 5.15, [*CPU 主机线程*\ 框架与驱动发射]),
    (3.15, 3.95, [*PCIe DMA 流*\ 主机与设备传输]),
    (1.95, 2.75, [*设备计算流*\ 算子核函数执行]),
    (0.75, 1.55, [*集合通信流*\ 多卡梯度归约]),
  )

  for (y1, y2, title) in lanes {
    rect((0.16, y1), (2.22, y2), radius: 0.08, fill: grey.lighten(35%), stroke: 0.65pt + ink.lighten(35%))
    content((1.19, (y1 + y2) / 2), anchor: "center", align(center, tiny(title)))
    rect((2.34, y1), (13.66, y2), radius: 0.06, fill: grey.lighten(75%), stroke: 0.5pt + ink.lighten(65%))
  }

  // 阶段 1 可分页拷贝阻塞
  unit(draw, (2.42, 4.42), (3.86, 5.08), tiny[可分页拷入\ 阻塞主机], bg: warn.lighten(88%), c: warn)
  unit(draw, (2.42, 3.22), (3.86, 3.88), tiny[H2D 搬运], bg: warn.lighten(90%), c: warn)
  line((3.14, 4.42), (3.14, 3.88), stroke: 0.75pt + warn, mark: arrow(warn))

  // 阶段 2 主机受限发射气泡
  unit(draw, (3.94, 4.42), (4.76, 5.08), tiny[发 `K1`], bg: white, c: ink)
  unit(draw, (4.84, 4.42), (6.44, 5.08), tiny[Python 开销\ 延迟发 `K2`], bg: warn.lighten(88%), c: warn)
  unit(draw, (4.28, 2.02), (4.92, 2.68), tiny[`K1`], new: true)
  unit(draw, (6.24, 2.02), (6.88, 2.68), tiny[`K2`], new: true)
  line((4.35, 4.42), (4.55, 2.68), stroke: 0.7pt + accent, mark: arrow(accent))
  line((6.10, 4.42), (6.42, 2.68), stroke: 0.7pt + accent, mark: arrow(accent))
  line((4.96, 2.35), (6.20, 2.35), stroke: 0.85pt + warn, mark: (start: "stealth", end: "stealth", fill: warn, scale: 0.55))
  content((5.58, 2.93), anchor: "center", tiny(text(fill: warn)[*主机发射气泡*]))

  // 阶段 3 隐式同步 .item() 停顿
  unit(draw, (6.52, 4.42), (7.32, 5.08), tiny[发 `B1`], bg: white, c: ink)
  unit(draw, (6.96, 2.02), (8.46, 2.68), tiny[`B1` 反向计算], new: true)
  line((6.92, 4.42), (7.22, 2.68), stroke: 0.7pt + accent, mark: arrow(accent))
  unit(draw, (7.40, 4.42), (8.66, 5.08), tiny[`.item()`\ 冻结主机], bg: warn.lighten(88%), c: warn)
  line((8.46, 2.68), (8.46, 4.42), stroke: 0.75pt + warn, mark: arrow(warn))
  unit(draw, (8.74, 4.42), (9.56, 5.08), tiny[发 `B2`], bg: white, c: ink)
  line((8.50, 2.35), (9.44, 2.35), stroke: 0.85pt + warn, mark: (start: "stealth", end: "stealth", fill: warn, scale: 0.55))
  content((8.97, 2.93), anchor: "center", tiny(text(fill: warn)[*同步空窗*]))

  // 阶段 4 计算与集合通信重叠 + 暴露缺口
  unit(draw, (9.48, 2.02), (12.06, 2.68), tiny[`B2` 底层反向核函数], new: true, w: 0.9pt)
  line((9.18, 4.42), (9.68, 2.68), stroke: 0.7pt + accent, mark: arrow(accent))
  unit(draw, (9.72, 4.42), (11.38, 5.08), tiny[锁页预取\ 下一批数据], bg: ok.lighten(90%), c: ok)
  unit(draw, (10.05, 3.22), (11.82, 3.88), tiny[锁页异步 H2D], bg: ok.lighten(90%), c: ok)

  unit(draw, (9.62, 0.82), (13.56, 1.48), tiny[`All-Reduce` 跨卡梯度归约通信], bg: ok.lighten(88%), c: ok, w: 0.85pt)

  line((9.62, 0.46), (12.06, 0.46), stroke: 0.9pt + ok, mark: (start: "stealth", end: "stealth", fill: ok, scale: 0.55))
  content((10.84, 0.23), anchor: "center", tiny(text(fill: ok)[*计算通信重叠区*]))

  line((12.12, 0.46), (13.56, 0.46), stroke: 0.9pt + warn, mark: (start: "stealth", end: "stealth", fill: warn, scale: 0.55))
  content((12.84, 0.23), anchor: "center", tiny(text(fill: warn)[*暴露缺口*]))
})
