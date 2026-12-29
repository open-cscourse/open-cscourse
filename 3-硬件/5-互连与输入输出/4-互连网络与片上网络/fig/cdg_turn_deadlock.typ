// 3.5.4 虫孔交换四角环形通道依赖死锁与转向禁止破环
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：四角环形通道依赖死锁
  rect((0, 0), (5.9, 6.2), radius: 0.14, fill: bad.lighten(95%), stroke: 0.7pt + bad.lighten(30%))
  content((2.95, 5.78), anchor: "center", small(text(fill: bad)[四角虫孔占线环形死锁]))

  boxnode(draw, (0.65, 4.15), (1.95, 4.95), tiny[R01], bg: white, c: ink)
  boxnode(draw, (3.95, 4.15), (5.25, 4.95), tiny[R11], bg: white, c: ink)
  boxnode(draw, (0.65, 1.85), (1.95, 2.65), tiny[R00], bg: white, c: ink)
  boxnode(draw, (3.95, 1.85), (5.25, 2.65), tiny[R10], bg: white, c: ink)

  line((2.00, 4.55), (3.90, 4.55), stroke: 1.05pt + bad, mark: arrow(bad))
  content((2.95, 5.18), anchor: "center", tiny(text(fill: bad)[C1 占东等南]))
  line((4.60, 4.10), (4.60, 2.70), stroke: 1.05pt + bad, mark: arrow(bad))
  content((4.60, 3.40), anchor: "east", tiny(text(fill: bad)[C2 等西 ]))
  line((3.90, 2.25), (2.00, 2.25), stroke: 1.05pt + bad, mark: arrow(bad))
  content((2.95, 1.56), anchor: "center", tiny(text(fill: bad)[C3 占西等北]))
  line((1.30, 2.70), (1.30, 4.10), stroke: 1.05pt + bad, mark: arrow(bad))
  content((1.35, 3.40), anchor: "west", tiny(text(fill: bad)[ C0 等东]))

  boxnode(draw, (0.40, 0.32), (5.50, 1.22),
    tiny(text(fill: bad)[C0→C1→C2→C3 闭环互锁停顿]),
    bg: white, c: bad)

  // 中栏：维序 XY 路由
  rect((6.2, 0), (11.65, 6.2), radius: 0.14, fill: okcol.lighten(95%), stroke: 0.7pt + okcol.lighten(30%))
  content((8.92, 5.78), anchor: "center", small(text(fill: okcol)[维序 XY 路由（禁 4 转弯）]))

  // 画出 X->Y 允许箭头与 Y->X 禁止虚线
  line((7.05, 4.45), (8.55, 4.45), stroke: 1.0pt + okcol)
  line((8.55, 4.45), (8.55, 3.15), stroke: 1.0pt + okcol, mark: arrow(okcol))
  content((7.80, 4.82), anchor: "center", tiny(text(fill: okcol)[允许 X→Y]))

  line((9.75, 3.15), (9.75, 4.45), stroke: (paint: bad, thickness: 1.0pt, dash: "dashed"))
  line((9.75, 4.45), (11.15, 4.45), stroke: (paint: bad, thickness: 1.0pt, dash: "dashed"), mark: arrow(bad))
  content((10.45, 4.82), anchor: "center", tiny(text(fill: bad)[禁全部 Y→X]))

  boxnode(draw, (6.55, 0.32), (11.30, 2.72),
    tiny[先走水平 X 至列偏移归零\ 再走垂直 Y 抵达终点\ 禁全部 4 种 Y→X 转弯\ 顺逆两环各断两处],
    bg: white, c: okcol)

  // 右栏：西向优先转弯模型与逃逸虚通道
  rect((11.95, 0), (17.4, 6.2), radius: 0.14, fill: accent.lighten(95%), stroke: 0.7pt + accent.lighten(30%))
  content((14.68, 5.78), anchor: "center", small(text(fill: accent)[西向优先（仅禁 2 转弯）]))

  line((13.65, 3.15), (13.65, 4.45), stroke: (paint: bad, thickness: 1.0pt, dash: "dashed"))
  line((13.65, 4.45), (12.45, 4.45), stroke: (paint: bad, thickness: 1.0pt, dash: "dashed"), mark: arrow(bad))
  content((13.10, 4.82), anchor: "center", tiny(text(fill: bad)[禁北/南转西]))

  line((15.05, 3.15), (15.05, 4.45), stroke: 1.0pt + okcol)
  line((15.05, 4.45), (16.55, 4.45), stroke: 1.0pt + okcol, mark: arrow(okcol))
  content((15.85, 4.82), anchor: "center", tiny(text(fill: okcol)[留 6 转弯避堵]))

  boxnode(draw, (12.30, 0.32), (17.05, 2.72),
    tiny[向西包出发先走完西向\ 仅禁北转西与南转西\ 保留 6 转弯绕局部拥塞\ 全自适应配无环逃逸道],
    bg: white, c: accent)
})
