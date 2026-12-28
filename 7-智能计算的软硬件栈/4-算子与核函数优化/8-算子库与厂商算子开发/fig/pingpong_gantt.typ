// 7.4.8 TQue 四步队列原语状态流转与单缓冲对比乒乓双缓冲的三级流水周期重叠甘特图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 上半区 TQue 四步队列原语状态流转 (y: 4.25 .. 6.18)
  rect((0, 4.25), (14.20, 6.18), radius: 0.12, fill: grey.lighten(45%), stroke: 0.75pt + ink.lighten(35%))
  content((7.10, 5.88), anchor: "center", [*`TQue` 队列四步生命周期原语与跨单元隐式事件同步*])

  let qbw = 3.05
  let qgap = 0.50
  let qsteps = (
    (0.25 + 0 * (qbw + qgap), [*1. `AllocTensor`*], [从队列空闲池取出槽位 \ 槽位耗尽时阻塞等待]),
    (0.25 + 1 * (qbw + qgap), [*2. 发射指令后 `EnQue`*], [向硬件队列发异步指令 \ 将句柄推入就绪队列]),
    (0.25 + 2 * (qbw + qgap), [*3. 下游调用 `DeQue`*], [消费者按序取就绪分块 \ 自动触发跨队列事件同步]),
    (0.25 + 3 * (qbw + qgap), [*4. 消费毕 `FreeTensor`*], [归还缓冲槽至空闲池 \ 供后续分块乒乓复用]),
  )

  for i in range(4) {
    let (qx, qt, qd) = qsteps.at(i)
    unit(draw, (qx, 4.42), (qx + qbw, 5.60),
      align(center)[#text(fill: accent)[#qt] \ #tiny(qd)],
      new: true, w: 0.8pt)
    if i < 3 {
      line((qx + qbw + 0.03, 5.01), (qx + qbw + qgap - 0.03, 5.01),
        stroke: 0.8pt + accent, mark: arrow(accent))
    }
  }

  // 下半区左 单缓冲串行阻塞甘特图 (0 .. 6.95, y: 0.10 .. 4.00)
  rect((0, 0.10), (6.95, 4.00), radius: 0.12, fill: grey.lighten(45%), stroke: 0.75pt + ink.lighten(35%))
  content((3.475, 3.70), anchor: "center", [*单缓冲（`BUFFER_NUM` 为 1，4 块共 9 拍）*])

  let lx0 = 1.45
  let us = 0.56
  content((0.75, 3.05), anchor: "center", tiny[*MTE2 搬入*])
  content((0.75, 2.20), anchor: "center", tiny[*Vector 计算*])
  content((0.75, 1.35), anchor: "center", tiny[*MTE3 搬出*])

  let s_tiles = (
    (0, 0, 1, 2, [T0]),
    (1, 2, 3, 4, [T1]),
    (2, 4, 5, 6, [T2]),
    (3, 6, 7, 8, [T3]),
  )
  for (idx, ti, tc, to, lbl) in s_tiles {
    unit(draw, (lx0 + ti * us, 2.76), (lx0 + (ti + 1) * us, 3.34), tiny[#lbl], new: true, w: 0.65pt)
    unit(draw, (lx0 + tc * us, 1.91), (lx0 + (tc + 1) * us, 2.49), tiny[#lbl], bg: ok_col.lighten(88%), c: ok_col, w: 0.65pt)
    unit(draw, (lx0 + to * us, 1.06), (lx0 + (to + 1) * us, 1.64), tiny[#lbl], bg: warn.lighten(90%), c: warn, w: 0.65pt)
  }
  rect((lx0 + 1 * us, 2.76), (lx0 + 2 * us, 3.34), stroke: (paint: warn, thickness: 0.65pt, dash: "dashed"), fill: white)
  content((3.475, 0.52), anchor: "center", tiny(text(fill: warn)[唯一输入槽被计算占用，MTE2 每隔一拍停顿等待释放]))

  // 下半区右 乒乓双缓冲重叠甘特图 (7.25 .. 14.20, y: 0.10 .. 4.00)
  rect((7.25, 0.10), (14.20, 4.00), radius: 0.12, fill: grey.lighten(45%), stroke: 0.75pt + ink.lighten(35%))
  content((10.725, 3.70), anchor: "center", [*乒乓双缓冲（`BUFFER_NUM` 为 2，4 块共 6 拍）*])

  let rx0 = 8.75
  let ud = 0.82
  content((8.00, 3.05), anchor: "center", tiny[*MTE2 搬入*])
  content((8.00, 2.20), anchor: "center", tiny[*Vector 计算*])
  content((8.00, 1.35), anchor: "center", tiny[*MTE3 搬出*])

  rect((rx0 + 2 * ud, 0.96), (rx0 + 4 * ud, 3.44), radius: 0.06,
    fill: accent.lighten(94%), stroke: (paint: accent, thickness: 0.7pt, dash: "dashed"))

  let d_tiles = (
    (0, [T0(A)]),
    (1, [T1(B)]),
    (2, [T2(A)]),
    (3, [T3(B)]),
  )
  for (t0, lbl) in d_tiles {
    unit(draw, (rx0 + t0 * ud, 2.76), (rx0 + (t0 + 1) * ud, 3.34), tiny[#lbl], new: true, w: 0.65pt)
    unit(draw, (rx0 + (t0 + 1) * ud, 1.91), (rx0 + (t0 + 2) * ud, 2.49), tiny[#lbl], bg: ok_col.lighten(88%), c: ok_col, w: 0.65pt)
    unit(draw, (rx0 + (t0 + 2) * ud, 1.06), (rx0 + (t0 + 3) * ud, 1.64), tiny[#lbl], bg: warn.lighten(90%), c: warn, w: 0.65pt)
  }
  content((10.725, 0.52), anchor: "center", tiny(text(fill: ok_col)[双槽乒乓交替周转，稳态下搬入、计算与搬出满载重叠]))
})
