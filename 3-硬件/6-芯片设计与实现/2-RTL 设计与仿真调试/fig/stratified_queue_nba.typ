#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0.15), (8.45, 8.35), radius: 0.14, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((4.22, 7.92), anchor: "center", [分层事件调度队列])

  boxnode(draw, (0.40, 5.85), (7.65, 7.40),
    [1. 主动区 Active\ #small[求值组合与 `=`，读旧态算 `<=`]],
    bg: accent.lighten(90%), c: accent)

  boxnode(draw, (0.40, 4.25), (7.65, 5.35),
    [2. 非主动区 Inactive\ #tiny[零延迟挂起，可综合禁用]],
    bg: white, c: ink)

  boxnode(draw, (0.40, 2.25), (7.65, 3.75),
    [3. 非阻塞更新区 NBA\ #small[批量写回 `<=` 左端寄存器]],
    bg: okcol.lighten(90%), c: okcol)

  boxnode(draw, (0.40, 0.55), (7.65, 1.75),
    [4. 延后区 Postponed\ #tiny[信号稳定后断言与采样波形]],
    bg: grey.lighten(35%), c: ink)

  line((4.02, 5.85), (4.02, 5.35), stroke: 0.85pt + accent, mark: arrow(accent))
  line((4.02, 4.25), (4.02, 3.75), stroke: 0.85pt + ink, mark: arrow(ink))
  line((4.02, 2.25), (4.02, 1.75), stroke: 0.85pt + okcol, mark: arrow(okcol))

  line((7.65, 3.00), (8.12, 3.00), (8.12, 6.62), (7.65, 6.62),
    stroke: (paint: okcol, thickness: 0.8pt, dash: "dashed"), mark: arrow(okcol))

  rect((8.95, 0.15), (17.20, 8.35), radius: 0.14, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((13.07, 7.92), anchor: "center", [移位器 `(10, 20, 30)` 入 `99`])

  boxnode(draw, (9.30, 4.45), (16.85, 7.40),
    [误用阻塞赋值 `=`\ #small[Active 区当场覆写，引发竞态\ 正向穿透得 `(99, 99, 99)`\ 逆向调度得 `(99, 10, 20)`]],
    bg: bad.lighten(92%), c: bad)

  boxnode(draw, (9.30, 0.55), (16.85, 3.85),
    [规范用非阻塞赋值 `<=`\ #small[Active 区全读旧值 `10` 与 `20`\ NBA 区一次性统一提交\ 任意次序恒得 `(99, 10, 20)`]],
    bg: okcol.lighten(90%), c: okcol)
})
