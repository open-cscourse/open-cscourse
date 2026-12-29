// 3.5.4 二维网格对分切面与折叠环面短跳线对比
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：4x4 网格对分切面与直径
  rect((0, 0), (8.2, 6.6), radius: 0.14, fill: grey.lighten(65%), stroke: 0.7pt + ink.lighten(40%))
  content((4.1, 6.18), anchor: "center", small[4×4 二维网格对分切面与网络直径])

  let gx0 = 1.05
  let gy0 = 2.15
  let dx = 1.38
  let dy = 0.96
  for r in range(4) {
    for c in range(4) {
      let cx = gx0 + c * dx
      let cy = gy0 + (3 - r) * dy
      let on_diam = (r == 0) or (c == 3)
      boxnode(draw, (cx - 0.34, cy - 0.24), (cx + 0.34, cy + 0.24),
        tiny[#str(r)#str(c)],
        bg: if on_diam { accent.lighten(84%) } else { white },
        c: if on_diam { accent } else { ink.lighten(25%) })
      if c < 3 {
        let is_d = (r == 0)
        line((cx + 0.34, cy), (cx + dx - 0.34, cy),
          stroke: (if is_d { 1.1pt } else { 0.7pt }) + (if is_d { bad } else { ink.lighten(20%) }))
      }
      if r < 3 {
        let is_d = (c == 3)
        line((cx, cy - 0.24), (cx, cy - dy + 0.24),
          stroke: (if is_d { 1.1pt } else { 0.7pt }) + (if is_d { bad } else { ink.lighten(20%) }))
      }
    }
  }
  let cut_x = gx0 + 1.5 * dx
  line((cut_x, 1.72), (cut_x, 5.56), stroke: (paint: bad, thickness: 1.0pt, dash: "dashed"))
  content((6.75, 4.45), anchor: "center", tiny(text(fill: bad)[直径 6 跳\ 切面断 4 线\ $B_C = 8$]))

  boxnode(draw, (0.35, 0.30), (7.85, 1.45),
    tiny[集中网格 4 核共 1 路由使直径减半\ 胖树多级交换达成全对分无阻塞带宽],
    bg: white, c: accent)

  // 右栏：朴素环面 vs 折叠环面
  rect((8.6, 0), (17.4, 6.6), radius: 0.14, fill: grey.lighten(65%), stroke: 0.7pt + ink.lighten(40%))
  content((13.0, 6.18), anchor: "center", small[朴素环面长回环线与折叠环面奇偶重排])

  // 朴素环面
  rect((8.9, 3.35), (17.1, 5.75), radius: 0.12, fill: bad.lighten(95%), stroke: 0.7pt + bad.lighten(30%))
  let rx = (9.65, 11.88, 14.12, 16.35)
  for i in range(4) {
    boxnode(draw, (rx.at(i) - 0.45, 3.72), (rx.at(i) + 0.45, 4.38), tiny[R#str(i)], bg: white, c: ink)
  }
  for i in range(3) {
    line((rx.at(i) + 0.45, 4.05), (rx.at(i + 1) - 0.45, 4.05), stroke: 0.85pt + accent, mark: biarrow(accent))
    content(((rx.at(i) + rx.at(i + 1)) / 2, 3.68), anchor: "center", tiny[1L])
  }
  line((rx.at(0), 4.38), (rx.at(0), 4.92), stroke: 1.05pt + bad)
  line((rx.at(0), 4.92), (rx.at(3), 4.92), stroke: 1.05pt + bad)
  line((rx.at(3), 4.92), (rx.at(3), 4.40), stroke: 1.05pt + bad, mark: arrow(bad))
  content((13.0, 5.28), anchor: "center", tiny(text(fill: bad)[朴素环面：首尾回环长线跨 $(k-1)L$ 拖慢主频]))

  // 折叠环面
  rect((8.9, 0.30), (17.1, 3.05), radius: 0.12, fill: okcol.lighten(95%), stroke: 0.7pt + okcol.lighten(30%))
  let lf = ("R0", "R1", "R3", "R2")
  for i in range(4) {
    let odd = (i == 1) or (i == 2)
    boxnode(draw, (rx.at(i) - 0.45, 1.32), (rx.at(i) + 0.45, 1.98),
      tiny[#lf.at(i)],
      bg: if odd { accent.lighten(88%) } else { okcol.lighten(88%) },
      c: if odd { accent } else { okcol })
  }
  line((rx.at(0) + 0.45, 1.65), (rx.at(1) - 0.45, 1.65), stroke: 0.85pt + okcol, mark: biarrow(okcol))
  line((rx.at(2) + 0.45, 1.65), (rx.at(3) - 0.45, 1.65), stroke: 0.85pt + okcol, mark: biarrow(okcol))
  line((rx.at(1), 1.98), (rx.at(1), 2.42), stroke: 0.9pt + accent)
  line((rx.at(1), 2.42), (rx.at(3), 2.42), stroke: 0.9pt + accent)
  line((rx.at(3), 2.42), (rx.at(3), 2.00), stroke: 0.9pt + accent, mark: arrow(accent))
  content((13.0, 2.74), anchor: "center", tiny(text(fill: okcol)[折叠环面：奇偶交错把最长跨距封顶于 2L]))
  line((rx.at(0), 1.32), (rx.at(0), 0.84), stroke: 0.9pt + okcol)
  line((rx.at(0), 0.84), (rx.at(2), 0.84), stroke: 0.9pt + okcol)
  line((rx.at(2), 0.84), (rx.at(2), 1.30), stroke: 0.9pt + okcol, mark: arrow(okcol))
  content((13.0, 0.54), anchor: "center", tiny(text(fill: okcol)[R0 连 R3 与 R1 连 R2 均仅跨 2L]))
})
