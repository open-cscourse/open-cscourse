#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // Top: Record phase
  content((0.0, 6.05), anchor: "west", [*录制阶段：低开销固化边界非确定性输入*])

  box_node(draw, (0.0, 3.70), (5.2, 5.55),
    [*外部非确定性事件* \ #small[系统调用、时钟与信号]],
    bg: soft, c: ink)

  line((5.25, 4.62), (6.45, 4.62), stroke: 0.85pt + accent, mark: arrow(accent))
  content((5.85, 4.92), anchor: "south", small(text(fill: accent)[捕获]))

  box_node(draw, (6.5, 3.70), (11.9, 5.55),
    [*硬件 PMU 分支计数* \ #small[精确锚定异步抢占时刻]],
    bg: accent.lighten(90%), c: accent)

  line((11.95, 4.62), (13.15, 4.62), stroke: 0.85pt + accent, mark: arrow(accent))
  content((12.55, 4.92), anchor: "south", small(text(fill: accent)[落盘]))

  box_node(draw, (13.2, 3.70), (17.6, 5.55),
    [*紧凑重放踪迹* \ #small[固化线程指令交错]],
    bg: ok_col.lighten(90%), c: ok_col)

  // Bottom: Replay & Reverse-continue phase (flows right to left!)
  content((0.0, 2.75), anchor: "west", text(fill: accent)[*重放阶段：从崩溃点挂装硬件观察点反向回溯*])

  box_node(draw, (0.0, 0.35), (5.2, 2.25),
    [*指令 $k$ 最后改写处* \ #small[命中观察点当场停机]],
    bg: ok_col.lighten(88%), c: ok_col, w: 1.05pt)

  line((6.45, 1.30), (5.25, 1.30), stroke: 0.95pt + accent, mark: arrow(accent))
  content((5.85, 1.60), anchor: "south", small(text(fill: accent)[命中]))

  box_node(draw, (6.5, 0.35), (11.9, 2.25),
    [*按踪迹确定性倒退* \ #small[掠过无关只读指令流]],
    bg: accent.lighten(92%), c: accent)

  line((13.15, 1.30), (11.95, 1.30), stroke: 0.95pt + bad, mark: arrow(bad))
  content((12.55, 1.60), anchor: "south", small(text(fill: bad)[倒退]))

  box_node(draw, (13.2, 0.35), (17.6, 2.25),
    [*指令 $n$ 崩溃受害处* \ #small[对脏地址挂观察点]],
    bg: bad.lighten(88%), c: bad)
})
