// 带状仿射空位动态规划（Gotoh）、反斜线并行波前与 WFA 按得分推进示意
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (17.6, 8.0), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((8.8, 7.62), anchor: "center", [带状仿射动态规划、反斜线波前与波前比对加速])

  rect((0.4, 0.45), (8.2, 7.15), radius: 0.12, fill: white, stroke: 0.75pt + blue)
  content((4.3, 6.78), anchor: "center", small(text(fill: blue)[窄带裁剪（$|j - i| lt.eq w$，跳灰区）]))

  content((4.5, 6.2), anchor: "center", tiny[参考列 $j ->$])
  content((1.05, 3.6), anchor: "center", tiny[读\ 段\ 行\ $i$])

  let x0 = 1.65
  let y0 = 1.45
  let cs = 0.72
  for r in range(6) {
    for c in range(6) {
      let cx = x0 + c * cs
      let cy = y0 + (5 - r) * cs
      let diff = calc.abs(r - c)
      let fcol = if diff <= 1 {
        if r + c == 5 { red_bg } else { blue_bg }
      } else {
        rgb("#E2E8F0")
      }
      let scol = if diff <= 1 {
        if r + c == 5 { redc } else { blue }
      } else {
        border
      }
      rect((cx, cy), (cx + cs, cy + cs), fill: fcol, stroke: 0.6pt + scol)
    }
  }

  line((x0 + 1.8 * cs, y0 + 2.2 * cs), (x0 + 4.2 * cs, y0 + 4.6 * cs),
    stroke: (paint: redc, thickness: 1.1pt, dash: "dashed"))
  let tx = x0 + 4.5 * cs
  let ty = y0 + 1.5 * cs
  line((tx - 0.55, ty + 0.55), (tx - 0.08, ty + 0.08), stroke: 0.85pt + green, mark: arrow(green))
  line((tx, ty + 0.55), (tx, ty + 0.12), stroke: 0.85pt + green, mark: arrow(green))
  line((tx - 0.55, ty), (tx - 0.12, ty), stroke: 0.85pt + green, mark: arrow(green))

  content((4.3, 0.92), anchor: "center", tiny(text(fill: redc)[红格：同反斜线 $i+j=k$ 无依赖，可并行]))

  boxnode(draw, (8.7, 5.1), (17.2, 7.15),
    small(text(fill: blue)[1. Gotoh 三状态仿射与带状裁剪\ 维护 $M, I, D$ 区分开启 $o$ 与延续 $e$\ 带宽 $2w+1$ 将 $O(m^2)$ 压至 $O(w m)$]),
    bg: blue_bg, c: blue)

  boxnode(draw, (8.7, 2.75), (17.2, 4.75),
    small(text(fill: orange)[2. 反斜线并行与 Myers 位向量\ 反斜线适配 SIMD 与脉动阵列\ Myers 将列差分打包为 64 位寄存器运算]),
    bg: orange_bg, c: orange)

  boxnode(draw, (8.7, 0.45), (17.2, 2.4),
    small(text(fill: green)[3. 波前比对（WFA）按罚分推进\ 沿对角线跳过精确匹配，复杂度 $O(n s)$\ 高相似读段 $s$ 极小，免算绝大部分单元]),
    bg: green_bg, c: green)
})
