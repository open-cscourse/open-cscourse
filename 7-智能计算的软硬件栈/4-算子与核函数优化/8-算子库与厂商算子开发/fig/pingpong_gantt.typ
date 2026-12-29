// 7.4.8 单缓冲停顿与乒乓双缓冲重叠的三级流水时序对比
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左面板 单缓冲 (x: 0 .. 8.7)
  rect((0.0, 0.0), (8.70, 5.15), radius: 0.16, fill: bg_grey, stroke: 0.8pt + c_grey)
  content((4.35, 4.72), anchor: "center",
    text(fill: ink, weight: "medium")[单缓冲（`BUFFER_NUM` 为 1，4 块共 9 拍）])

  let lx0 = 1.95
  let us = 0.70
  content((1.00, 3.82), anchor: "center", small[MTE2 搬入])
  content((1.00, 2.72), anchor: "center", small[Vector 计算])
  content((1.00, 1.62), anchor: "center", small[MTE3 搬出])

  let s_tiles = (
    (0, 1, 2, [T0]),
    (2, 3, 4, [T1]),
    (4, 5, 6, [T2]),
    (6, 7, 8, [T3]),
  )
  for (ti, tc, to, lbl) in s_tiles {
    box_node(draw, (lx0 + ti * us, 3.42), (lx0 + (ti + 1) * us, 4.22), tiny[#lbl], tone: "blue")
    box_node(draw, (lx0 + tc * us, 2.32), (lx0 + (tc + 1) * us, 3.12), tiny[#lbl], tone: "green")
    box_node(draw, (lx0 + to * us, 1.22), (lx0 + (to + 1) * us, 2.02), tiny[#lbl], tone: "orange")
  }
  for st in (1, 3, 5) {
    rect((lx0 + st * us, 3.42), (lx0 + (st + 1) * us, 4.22),
      stroke: (paint: bad, thickness: 0.7pt, dash: "dashed"), fill: white)
  }
  content((4.35, 0.55), anchor: "center", small(text(fill: bad)[唯一输入槽被计算占用，搬入隔拍空转]))

  // 右面板 乒乓双缓冲 (x: 9.3 .. 18.0)
  rect((9.30, 0.0), (18.00, 5.15), radius: 0.16, fill: bg_grey, stroke: 0.8pt + c_grey)
  content((13.65, 4.72), anchor: "center",
    text(fill: ink, weight: "medium")[乒乓双缓冲（`BUFFER_NUM` 为 2，4 块共 6 拍）])

  let rx0 = 11.25
  let ud = 1.05
  content((10.30, 3.82), anchor: "center", small[MTE2 搬入])
  content((10.30, 2.72), anchor: "center", small[Vector 计算])
  content((10.30, 1.62), anchor: "center", small[MTE3 搬出])

  rect((rx0 + 2 * ud, 1.08), (rx0 + 4 * ud, 4.36), radius: 0.10,
    fill: white, stroke: (paint: c_blue, thickness: 0.8pt, dash: "dashed"))

  let d_tiles = (
    (0, [T0(A)]),
    (1, [T1(B)]),
    (2, [T2(A)]),
    (3, [T3(B)]),
  )
  for (t0, lbl) in d_tiles {
    box_node(draw, (rx0 + t0 * ud, 3.42), (rx0 + (t0 + 1) * ud, 4.22), tiny[#lbl], tone: "blue")
    box_node(draw, (rx0 + (t0 + 1) * ud, 2.32), (rx0 + (t0 + 2) * ud, 3.12), tiny[#lbl], tone: "green")
    box_node(draw, (rx0 + (t0 + 2) * ud, 1.22), (rx0 + (t0 + 3) * ud, 2.02), tiny[#lbl], tone: "orange")
  }
  content((13.65, 0.55), anchor: "center", small(text(fill: c_green)[双槽交替周转，稳态下三队列满载重叠]))
})
