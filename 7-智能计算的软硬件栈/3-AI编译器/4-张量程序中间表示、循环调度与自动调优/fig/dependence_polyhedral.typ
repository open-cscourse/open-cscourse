// 7.3.4 二维循环迭代空间依赖向量与多面体仿射倾斜变换合法性示意图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.20

  // 面板 (a) 反斜向依赖 (<, >) 禁止交换循环
  unit(draw, (0, 0.15), (4.42, 5.85), [], bg: grey.lighten(55%), c: ink, w: 0.75pt)
  content((2.21, 5.50), anchor: "center", [*（a）方向 `(<, >)` 禁止交换*])
  content((2.21, 5.10), anchor: "center", tiny[`A[i, j] = A[i-1, j+1] + 1`])
  content((2.35, 4.64), anchor: "center", tiny[$j$ 轴向右递增（$0 -> 2$）])

  let ax0 = 1.32
  let ay0 = 2.08
  let step = 0.98
  let cr = 0.21
  content((0.55, ay0 + step), anchor: "center", align(center, tiny[$i$ 轴\ 向下]))

  for i in range(3) {
    for j in range(3) {
      let px = ax0 + j * step
      let py = ay0 + (2 - i) * step
      circle((px, py), radius: cr, fill: white, stroke: 0.8pt + ink)
      content((px, py), anchor: "center", tiny[#i,#j])
    }
  }
  // 依赖箭头 (i-1, j+1) -> (i, j)
  for i in (1, 2) {
    for j in (0, 1) {
      let x1 = ax0 + (j + 1) * step - 0.15
      let y1 = ay0 + (2 - (i - 1)) * step - 0.15
      let x2 = ax0 + j * step + 0.15
      let y2 = ay0 + (2 - i) * step + 0.15
      line((x1, y1), (x2, y2), stroke: 0.85pt + warn, mark: arrow(warn))
    }
  }
  unit(draw, (0.20, 0.38), (4.22, 1.58),
    align(center)[#tiny[距离向量 $d = (1, -1)$ 字典序为正 \ 交换内外层后变为 $(-1, 1)$ 为负 \ 倒置先写后读次序导致结果错误]],
    bg: warn.lighten(92%), c: warn, w: 0.75pt)

  // 面板 (b) 二维波前依赖阻断直接并行
  unit(draw, (4.89, 0.15), (9.31, 5.85), [], bg: grey.lighten(55%), c: ink, w: 0.75pt)
  content((7.10, 5.50), anchor: "center", [*（b）二维波前依赖网格*])
  content((7.10, 5.10), anchor: "center", tiny[`A[i, j] = f(A[i-1, j], A[i, j-1])`])
  content((7.10, 4.64), anchor: "center", tiny(text(fill: accent)[虚线对角线为等波前 $i + j$]))

  let bx0 = 6.12
  // 对角波前虚线 i + j = const
  line((bx0 - 0.22, ay0 + step - 0.22), (bx0 + step + 0.22, ay0 + 2 * step + 0.22),
    stroke: (paint: accent, thickness: 0.75pt, dash: "dashed"))
  line((bx0 - 0.22, ay0 - 0.22), (bx0 + 2 * step + 0.22, ay0 + 2 * step + 0.22),
    stroke: (paint: accent, thickness: 0.75pt, dash: "dashed"))
  line((bx0 + step - 0.22, ay0 - 0.22), (bx0 + 2 * step + 0.22, ay0 + step + 0.22),
    stroke: (paint: accent, thickness: 0.75pt, dash: "dashed"))

  for i in range(3) {
    for j in range(3) {
      let px = bx0 + j * step
      let py = ay0 + (2 - i) * step
      if j < 2 {
        line((px + cr, py), (px + step - cr, py), stroke: 0.8pt + warn, mark: arrow(warn))
      }
      if i < 2 {
        line((px, py - cr), (px, py - step + cr), stroke: 0.8pt + warn, mark: arrow(warn))
      }
      circle((px, py), radius: cr, fill: white, stroke: 0.8pt + ink)
      content((px, py), anchor: "center", tiny[#i,#j])
    }
  }
  unit(draw, (5.09, 0.38), (9.11, 1.58),
    align(center)[#tiny[同时携带 $(1, 0)$ 与 $(0, 1)$ 依赖 \ 直接并行外层 $i$ 或内层 $j$ 均违例 \ 唯独虚线波前 $i + j$ 内部互不依赖]],
    bg: white, c: accent, w: 0.75pt)

  // 面板 (c) 多面体仿射倾斜变换
  unit(draw, (9.78, 0.15), (W, 5.85), [], bg: accent.lighten(93%), c: accent, w: 0.85pt)
  content((11.99, 5.50), anchor: "center", text(fill: accent)[*（c）多面体仿射倾斜变换*])
  content((11.99, 5.10), anchor: "center", tiny[新坐标 $t = i + j$（外层），$p = i$（内层）])
  content((11.99, 4.64), anchor: "center", tiny[逻辑时间步 $t = 0 -> 4$ 向右顺序推进])

  let cx0 = 10.35
  let dt = 0.82
  let dp = 0.96
  let cr2 = 0.19

  // 高亮同一 t 列的并行组
  for t in range(5) {
    let tx = cx0 + t * dt
    let p_min = calc.max(0, t - 2)
    let p_max = calc.min(2, t)
    if p_max > p_min {
      let y_top = ay0 + (2 - p_min) * dp + 0.27
      let y_bot = ay0 + (2 - p_max) * dp - 0.27
      rect((tx - 0.24, y_bot), (tx + 0.24, y_top), radius: 0.08, fill: okc.lighten(86%), stroke: 0.7pt + okc)
    }
  }
  for i in range(3) {
    for j in range(3) {
      let t = i + j
      let px = cx0 + t * dt
      let py = ay0 + (2 - i) * dp
      if j < 2 {
        line((px + cr2, py), (px + dt - cr2, py), stroke: 0.65pt + ink, mark: arrow(ink))
      }
      if i < 2 {
        line((px + 0.14, py - 0.13), (px + dt - 0.14, py - dp + 0.13), stroke: 0.65pt + ink, mark: arrow(ink))
      }
    }
  }
  for i in range(3) {
    for j in range(3) {
      let t = i + j
      let px = cx0 + t * dt
      let py = ay0 + (2 - i) * dp
      circle((px, py), radius: cr2, fill: white, stroke: 0.85pt + okc)
      content((px, py), anchor: "center", tiny[#i,#j])
    }
  }
  unit(draw, (9.98, 0.38), (14.00, 1.58),
    align(center)[#tiny[新距离向量变为 $(1, 0)$ 与 $(1, 1)$ \ 外层 $t$ 严格大于零保证依赖次序 \ 绿框同列各点无垂直依赖可全并行]],
    bg: white, c: okc, w: 0.8pt)
})
