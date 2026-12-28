// 7.4.2 环形缓冲区满空屏障握手加奇偶相位位翻转复用状态与时序图（以 S = 2 双槽位为例）。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 总宽 14.20 cm
  // 上半部 单个环形槽位的状态机闭环 (y: 3.30 .. 5.75)
  rect((0.0, 3.25), (13.90, 5.75), radius: 0.12, fill: accent.lighten(96%), stroke: 0.8pt + accent)
  content((6.95, 5.45), anchor: "center", text(fill: accent)[*单个环形槽位 $s$ 的满空双屏障与奇偶相位翻转状态机*])

  unit(draw, (0.35, 3.80), (3.75, 5.15),
    align(center)[#small(text(fill: okc)[*槽位空闲态 `EMPTY`*])\
      #tiny[`empty[s]` 已就绪 \ 允许生产者覆写新分块]],
    bg: okc.lighten(92%), c: okc, w: 0.85pt)

  unit(draw, (5.05, 3.80), (8.80, 5.15),
    align(center)[#small(text(fill: gold)[*TMA 异步传输中*])\
      #tiny[生产者 `expect_tx` 登记字节 \ 硬件写完扣减至零翻 `full` 相位]],
    bg: gold.lighten(92%), c: gold, w: 0.85pt)

  unit(draw, (10.10, 3.80), (13.55, 5.15),
    align(center)[#small(text(fill: accent)[*槽位就绪态 `FULL`*])\
      #tiny[`full[s]` 相位匹配唤醒消费者 \ 张量核读完报到翻 `empty` 相位]],
    bg: white, c: accent, w: 0.85pt)

  line((3.75, 4.45), (5.05, 4.45), stroke: 0.85pt + gold, mark: arrow(gold))
  content((4.40, 4.78), anchor: "center", tiny[等空通过])

  line((8.80, 4.45), (10.10, 4.45), stroke: 0.85pt + accent, mark: arrow(accent))
  content((9.45, 4.78), anchor: "center", tiny[字节归零])

  // 底部回环箭头
  line((11.825, 3.80), (11.825, 3.55), (2.05, 3.55), (2.05, 3.80), stroke: 0.85pt + okc, mark: arrow(okc))
  content((6.95, 3.38), anchor: "center", tiny(text(fill: okc)[消费者提交 `arrive(empty[s])`，下一轮复用该槽位时目标相位翻转 `phase ^= 1`]))

  // 下半部 S = 2 双槽位跨轮回绕时序 (step = 0, 1, 2, 3) (y: 0.0 .. 3.00)
  rect((0.0, 0.0), (13.90, 3.00), radius: 0.12, fill: grey.lighten(45%), stroke: 0.8pt + ink)
  content((6.95, 2.72), anchor: "center", small[*双槽位（$S$ 取 $2$）连续 $4$ 步迭代的槽位编号与期望相位时序*])

  // 行标签
  content((1.30, 2.05), anchor: "center", tiny[*生产者线程束*])
  content((1.30, 1.15), anchor: "center", tiny[*消费者线程束*])
  content((1.30, 0.38), anchor: "center", tiny[*关键防护边界*])

  // 生产者 4 步
  let p_steps = (
    (2.45, 4.95, [步 $0$ 写槽 $0$ \ 期相 $0$（首轮免等）], accent),
    (5.08, 7.58, [步 $1$ 写槽 $1$ \ 期相 $0$（首轮免等）], accent),
    (7.71, 10.36, [步 $2$ 复用槽 $0$ \ 等空翻转后写期相 $1$], gold),
    (10.49, 13.15, [步 $3$ 复用槽 $1$ \ 等空翻转后写期相 $1$], gold),
  )
  for (x0, x1, txt, col) in p_steps {
    unit(draw, (x0, 1.65), (x1, 2.45), tiny(txt), bg: white, c: col, w: 0.75pt)
  }

  // 消费者 4 步（错开半拍重叠执行）
  let c_steps = (
    (3.05, 5.55, [步 $0$ 读槽 $0$ \ 等 `full[0]` 相 $0$], okc),
    (5.68, 8.18, [步 $1$ 读槽 $1$ \ 等 `full[1]` 相 $0$], okc),
    (8.31, 10.96, [步 $2$ 读槽 $0$ \ 等 `full[0]` 相 $1$], okc),
    (11.09, 13.70, [步 $3$ 读槽 $1$ \ 等 `full[1]` 相 $1$], okc),
  )
  for (x0, x1, txt, col) in c_steps {
    unit(draw, (x0, 0.75), (x1, 1.52), tiny(txt), bg: white, c: col, w: 0.75pt)
  }

  // 关键因果唤醒箭头
  line((5.55, 1.14), (7.71, 2.05), stroke: (paint: warn, thickness: 0.85pt, dash: "dashed"), mark: arrow(warn))

  content((8.05, 0.38), anchor: "center",
    tiny(text(fill: warn)[漏等 `empty[0]` 提前覆写将触发写后读竞态，回绕槽 $0$ 漏翻奇偶相位则会误判旧相位或死锁]))
})
