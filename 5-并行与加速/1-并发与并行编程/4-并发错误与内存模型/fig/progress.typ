// 第 1 步：两条线程的联合进度图。横轴是 T0 已经执行到哪里，纵轴是 T1，任何一次执行
// 都是一条只向右和向上走的折线。灰色是两条线程会同时持有同一把锁的区域，折线进不去；
// 红色方块里的每一条折线都必然撞上灰色区域，一旦走进去，死锁就无法避免。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let u = 0.95
  let X(i) = 0.9 + i * u
  let Y(i) = 0.9 + i * u
  // 不可进入的区域：横带是两条线程都想持有 0 号锁，竖带是都想持有 1 号锁
  rect((X(1), Y(2)), (X(4), Y(3)), stroke: none, fill: luma(225))
  rect((X(2), Y(1)), (X(3), Y(4)), stroke: none, fill: luma(225))
  rect((X(1), Y(1)), (X(2), Y(2)), stroke: 0.9pt + warn, fill: warn.lighten(85%))
  content((X(1.5), Y(1.62)), text(size: 5.5pt, fill: warn)[死锁区])
  // 坐标轴与刻度
  line((X(0), Y(0)), (X(5), Y(0)), stroke: 0.8pt + ink, mark: arrow(ink))
  line((X(0), Y(0)), (X(0), Y(5)), stroke: 0.8pt + ink, mark: arrow(ink))
  content((X(5) + 0.1, Y(0)), anchor: "west", small[T0 的进度])
  content((X(0), Y(5) + 0.12), anchor: "south", small[T1 的进度])
  for (i, t) in ((1, [锁 0]), (2, [锁 1]), (3, [放 1]), (4, [放 0])) {
    line((X(i), Y(0)), (X(i), Y(0) - 0.1), stroke: 0.6pt + ink)
    content((X(i), Y(0) - 0.16), anchor: "north", tiny(t))
  }
  for (i, t) in ((1, [锁 1]), (2, [锁 0]), (3, [放 0]), (4, [放 1])) {
    line((X(0), Y(i)), (X(0) - 0.1, Y(i)), stroke: 0.6pt + ink)
    content((X(0) - 0.16, Y(i)), anchor: "east", tiny(t))
  }
  // 两条折线：一条绕开了，一条走进死锁区
  line((X(0.1), Y(0.25)), (X(4.6), Y(0.25)), (X(4.6), Y(4.6)), stroke: 1.1pt + good)
  content((X(3.4), Y(0.2)), anchor: "north", text(size: 5.5pt, fill: good)[T0 先跑完再换 T1])
  line((X(0.1), Y(0.6)), (X(1.4), Y(0.6)), (X(1.4), Y(1.4)), stroke: 1.1pt + warn)
  circle((X(1.4), Y(1.4)), radius: 0.09, stroke: none, fill: warn)
  // 右边：此刻的等待图
  let cx = X(5) + 1.9
  box_(draw, (cx - 0.7, Y(3.4)), (cx + 0.7, Y(3.9)), tiny[线程 T0], col: accent)
  box_(draw, (cx - 0.7, Y(1.5)), (cx + 0.7, Y(2.0)), tiny[线程 T1], col: good)
  bezier((cx - 0.3, Y(3.4)), (cx - 0.3, Y(2.0)), (cx - 1.1, Y(2.7)),
    stroke: 1pt + warn, mark: arrow(warn))
  bezier((cx + 0.3, Y(2.0)), (cx + 0.3, Y(3.4)), (cx + 1.1, Y(2.7)),
    stroke: 1pt + warn, mark: arrow(warn))
  content((cx - 1.2, Y(2.7)), anchor: "east", text(size: 5.5pt, fill: warn)[等锁 1])
  content((cx + 1.2, Y(2.7)), anchor: "west", text(size: 5.5pt, fill: warn)[等锁 0])
  content((cx, Y(4.3)), anchor: "south", small[死锁形成时的等待图])
  content((cx, Y(1.1)), anchor: "north", align(center, tiny[两条边首尾相接，\ 成了一个环]))
})
