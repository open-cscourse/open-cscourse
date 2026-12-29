// 状态机回调地狱演进至有栈协程动态微栈与无栈协程编译期自动状态机。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 阶段 1：手写回调地狱
  rect((0, 0), (5.3, 6.6), radius: 0.14, fill: grey.lighten(55%), stroke: 0.75pt + bad.lighten(25%))
  content((2.65, 6.18), anchor: "center", text(fill: bad)[1. 手写嵌套回调])

  box_node(draw, (0.35, 4.35), (3.45, 5.55), [回调 `on_read`], bg: white, c: bad)
  box_node(draw, (1.10, 2.85), (4.20, 4.05), [嵌套 `on_auth`], bg: white, c: bad)
  box_node(draw, (1.85, 1.35), (4.95, 2.55), [深层 `on_db`], bg: bad.lighten(92%), c: bad)

  line((1.90, 4.35), (2.30, 4.05), stroke: 0.8pt + bad, mark: arrow(bad))
  line((2.65, 2.85), (3.05, 2.55), stroke: 0.8pt + bad, mark: arrow(bad))
  content((2.65, 0.55), anchor: "center", tiny(text(fill: bad)[状态碎片化，异常链断裂]))

  // 阶段 2：有栈协程
  rect((5.9, 0), (11.4, 6.6), radius: 0.14, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(30%))
  content((8.65, 6.18), anchor: "center", [2. 有栈协程（`goroutine`）])

  box_node(draw, (6.25, 3.85), (11.05, 5.55),
    [2 KiB 动态微栈\ #tiny[按需扩缩，保留调用帧]], bg: white, c: ink)
  box_node(draw, (6.25, 1.45), (11.05, 3.25),
    [任意函数深度挂起\ #tiny[用户态切寄存器与栈指针]], bg: white, c: accent)
  content((8.65, 0.55), anchor: "center", tiny[无签名传染，占独立微栈])

  // 阶段 3：无栈协程
  rect((12.0, 0), (17.6, 6.6), radius: 0.14, fill: grey.lighten(55%), stroke: 0.75pt + accent.lighten(15%))
  content((14.8, 6.18), anchor: "center", text(fill: accent)[3. 无栈协程（`async`/`await`）])

  box_node(draw, (12.35, 3.85), (17.25, 5.55),
    [编译期生成状态机帧\ #tiny[仅存状态号与跨 `await` 变量]], bg: accent.lighten(90%), c: accent)
  box_node(draw, (12.35, 1.45), (17.25, 3.25),
    [复用循环线程原生栈\ #tiny[`poll` 调用返回，零栈切换]], bg: white, c: ok_col)
  content((14.8, 0.55), anchor: "center", tiny(text(fill: accent)[数十字节帧，显式标挂起点]))

  line((5.30, 3.30), (5.90, 3.30), stroke: 0.85pt + accent, mark: arrow(accent))
  line((11.40, 3.30), (12.00, 3.30), stroke: 0.85pt + accent, mark: arrow(accent))
})
