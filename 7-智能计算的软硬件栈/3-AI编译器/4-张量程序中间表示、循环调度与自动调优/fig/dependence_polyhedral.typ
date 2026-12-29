// 7.3.4 二维循环依赖距离向量与多面体仿射倾斜变换（loop skewing）
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  let ay0 = 2.55
  let step = 1.12
  let cr = 0.24

  // 面板 (a) 反斜向依赖 (1, -1)
  box_node(draw, (0.0, 0.2), (5.5, 6.6), [], tone: "grey")
  content((2.75, 6.12), anchor: "center", small[（a）反斜向依赖 `d = (1, -1)`])
  let ax0 = 1.63
  for i in range(3) {
    for j in range(3) {
      let px = ax0 + j * step
      let py = ay0 + (2 - i) * step
      circle((px, py), radius: cr, fill: white, stroke: 0.8pt + c_grey)
      content((px, py), anchor: "center", tiny[#i,#j])
    }
  }
  for i in (1, 2) {
    for j in (0, 1) {
      let x1 = ax0 + (j + 1) * step - 0.17
      let y1 = ay0 + (2 - (i - 1)) * step - 0.17
      let x2 = ax0 + j * step + 0.17
      let y2 = ay0 + (2 - i) * step + 0.17
      line((x1, y1), (x2, y2), stroke: 0.9pt + c_orange, mark: arrow(c_orange))
    }
  }
  box_node(draw, (0.32, 0.55), (5.18, 1.95),
    small[交换循环后翻转为 `(-1, 1)` \ 颠倒先写后读次序故非法],
    tone: "orange")

  // 面板 (b) 二维波前依赖
  box_node(draw, (5.95, 0.2), (11.45, 6.6), [], tone: "grey")
  content((8.7, 6.12), anchor: "center", small[（b）双轴波前 `(1, 0)` 与 `(0, 1)`])
  let bx0 = 7.58
  line((bx0 - 0.24, ay0 + step - 0.24), (bx0 + step + 0.24, ay0 + 2 * step + 0.24),
    stroke: (paint: c_blue, thickness: 0.8pt, dash: "dashed"))
  line((bx0 - 0.24, ay0 - 0.24), (bx0 + 2 * step + 0.24, ay0 + 2 * step + 0.24),
    stroke: (paint: c_blue, thickness: 0.8pt, dash: "dashed"))
  line((bx0 + step - 0.24, ay0 - 0.24), (bx0 + 2 * step + 0.24, ay0 + step + 0.24),
    stroke: (paint: c_blue, thickness: 0.8pt, dash: "dashed"))
  for i in range(3) {
    for j in range(3) {
      let px = bx0 + j * step
      let py = ay0 + (2 - i) * step
      if j < 2 {
        line((px + cr, py), (px + step - cr, py), stroke: 0.85pt + c_orange, mark: arrow(c_orange))
      }
      if i < 2 {
        line((px, py - cr), (px, py - step + cr), stroke: 0.85pt + c_orange, mark: arrow(c_orange))
      }
      circle((px, py), radius: cr, fill: white, stroke: 0.8pt + c_grey)
      content((px, py), anchor: "center", tiny[#i,#j])
    }
  }
  box_node(draw, (6.27, 0.55), (11.13, 1.95),
    small[原轴 $i$ 与 $j$ 均携带依赖 \ 唯虚线对角波前 $i + j$ 独立],
    tone: "blue", bg: white)

  // 面板 (c) 多面体倾斜变换
  box_node(draw, (11.9, 0.2), (17.8, 6.6), [], tone: "blue")
  content((14.85, 6.12), anchor: "center", small(text(fill: c_blue)[（c）倾斜变换 $t = i + j, p = i$]))
  let cx0 = 13.0
  let dt = 0.92
  let dp = 1.10
  let cr2 = 0.22
  for t in range(5) {
    let tx = cx0 + t * dt
    let p_min = calc.max(0, t - 2)
    let p_max = calc.min(2, t)
    if p_max > p_min {
      let y_top = ay0 + (2 - p_min) * dp + 0.31
      let y_bot = ay0 + (2 - p_max) * dp - 0.31
      rect((tx - 0.28, y_bot), (tx + 0.28, y_top), radius: 0.09, fill: bg_green, stroke: 0.75pt + c_green)
    }
  }
  for i in range(3) {
    for j in range(3) {
      let t = i + j
      let px = cx0 + t * dt
      let py = ay0 + (2 - i) * dp
      if j < 2 {
        line((px + cr2, py), (px + dt - cr2, py), stroke: 0.7pt + c_grey, mark: arrow(c_grey))
      }
      if i < 2 {
        line((px + 0.15, py - 0.14), (px + dt - 0.15, py - dp + 0.14), stroke: 0.7pt + c_grey, mark: arrow(c_grey))
      }
    }
  }
  for i in range(3) {
    for j in range(3) {
      let t = i + j
      let px = cx0 + t * dt
      let py = ay0 + (2 - i) * dp
      circle((px, py), radius: cr2, fill: white, stroke: 0.85pt + c_green)
      content((px, py), anchor: "center", tiny[#i,#j])
    }
  }
  box_node(draw, (12.22, 0.55), (17.48, 1.95),
    small[外层时间步 $t$ 顺序推进 \ 绿框同列 $p$ 无依赖全并行],
    tone: "green")
})
