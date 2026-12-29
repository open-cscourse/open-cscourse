#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (8.6, 7.4), radius: 0.16, fill: grey.lighten(45%), stroke: 0.85pt + ink.lighten(35%))
  content((4.3, 6.88), anchor: "center", text(fill: ink)[离散堆链表对比竞技场连续池])

  rect((0.35, 3.85), (8.25, 6.30), radius: 0.14, fill: white, stroke: 0.8pt + bad)
  content((4.3, 5.88), anchor: "center", small(text(fill: bad)[离散 `malloc` 跨页指针追逐]))
  box_node(draw, (0.75, 4.65), (2.50, 5.45), tiny[节点 A \ 页 12], bg: bad.lighten(90%), c: bad)
  box_node(draw, (3.42, 4.65), (5.17, 5.45), tiny[节点 B \ 页 97], bg: bad.lighten(90%), c: bad)
  box_node(draw, (6.10, 4.65), (7.85, 5.45), tiny[节点 C \ 页 04], bg: bad.lighten(90%), c: bad)
  line((2.50, 5.05), (3.42, 5.05), stroke: 0.9pt + bad, mark: arrow(bad))
  line((5.17, 5.05), (6.10, 5.05), stroke: 0.9pt + bad, mark: arrow(bad))
  content((4.3, 4.22), anchor: "center", tiny[在途请求 $L = 1$，每跳串行等待 80 ns])

  rect((0.35, 0.55), (8.25, 3.35), radius: 0.14, fill: white, stroke: 0.8pt + okcol)
  content((4.3, 2.92), anchor: "center", small(text(fill: okcol)[竞技场连续池 + 4 B 整数下标]))
  for idx in range(4) {
    box_node(draw, (0.75 + idx * 1.80, 1.68), (2.42 + idx * 1.80, 2.48),
      tiny[槽 #idx], bg: okcol.lighten(86%), c: okcol)
  }
  content((4.3, 1.05), anchor: "center",
    tiny[相邻节点共处缓存行，激活硬件流式预取])

  rect((9.0, 0), (17.5, 7.4), radius: 0.16, fill: purple.lighten(95%), stroke: 0.85pt + purple)
  content((13.25, 6.88), anchor: "center", text(fill: purple)[二维莫顿 Z 阶曲线位交织])

  let gs = 0.96
  let gx = 13.25 - 2 * gs
  let gy = 2.42
  rect((gx, gy + 2 * gs), (gx + 2 * gs, gy + 4 * gs), fill: accent.lighten(85%), stroke: none)
  rect((gx + 2 * gs, gy + 2 * gs), (gx + 4 * gs, gy + 4 * gs), fill: okcol.lighten(85%), stroke: none)
  rect((gx, gy), (gx + 2 * gs, gy + 2 * gs), fill: gold.lighten(85%), stroke: none)
  rect((gx, gy), (gx + 4 * gs, gy + 2 * gs), fill: none, stroke: none)
  rect((gx + 2 * gs, gy), (gx + 4 * gs, gy + 2 * gs), fill: purple.lighten(85%), stroke: none)

  for r in range(4) {
    for c in range(4) {
      rect((gx + c * gs, gy + (3 - r) * gs), (gx + (c + 1) * gs, gy + (4 - r) * gs),
        fill: none, stroke: 0.55pt + ink.lighten(35%))
    }
  }
  let pts = ()
  for z in range(16) {
    let bx = calc.rem(z, 2) + 2 * calc.rem(calc.quo(z, 4), 2)
    let by = calc.rem(calc.quo(z, 2), 2) + 2 * calc.rem(calc.quo(z, 8), 2)
    let px = gx + (bx + 0.5) * gs
    let py = gy + (3.5 - by) * gs
    pts.push((px, py))
    circle((px, py), radius: 0.21, fill: white, stroke: 0.7pt + purple)
    content((px, py), anchor: "center", tiny[#z])
  }
  for k in range(15) {
    line(pts.at(k), pts.at(k + 1), stroke: 0.95pt + purple)
  }

  box_node(draw, (9.4, 0.55), (17.1, 2.05),
    tiny[位交织 $(x_1 x_0, y_1 y_0) mapsto y_1 x_1 y_0 x_0$ \
      任意 $2^m times 2^m$ 子象限占据连续一维地址],
    bg: white, c: purple)
})
