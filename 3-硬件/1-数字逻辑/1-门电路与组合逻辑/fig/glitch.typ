// 选择器的毛刺。a 和 b 都是 1，s 在时刻 0 由 1 变为 0；每个门的延迟是一个时间单位。
// 各条线的取值与 code/test.py 中 timing.trace 的结果一致。
#import "lib.typ": *
#import "@preview/cetz:0.5.3": canvas
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)

#canvas(length: 0.75cm, {
  import draw: *
  let T = 1.6                                   // 一个时间单位的宽度
  // 每条线在时刻 0 到 4 的取值
  let rows = (([$s$], (0, 0, 0, 0, 0), ink), ([g0（$s$ 的反相）], (0, 1, 1, 1, 1), ink),
              ([g1], (1, 1, 0, 0, 0), ink), ([g2], (0, 1, 1, 1, 1), ink), ([g3（输出 $y$）], (1, 1, 0, 1, 1), accent))
  for (r, (name, vals, col)) in rows.enumerate() {
    let y = -r * 1.3
    lab((-0.4, y + 0.35), name, col: col, anchor: "east")
    let pre = if r == 0 { 1 } else { vals.at(0) }      // s 在时刻 0 之前是 1，其他线的旧值就是时刻 0 的值
    let pts = ((-0.25, pre * 0.7 + y),)
    for (t, x) in vals.enumerate() {
      if t == 0 { pts.push((0, pre * 0.7 + y)); pts.push((0, x * 0.7 + y)) } else {
        pts.push((t * T, vals.at(t - 1) * 0.7 + y)); pts.push((t * T, x * 0.7 + y))
      }
    }
    pts.push((4 * T + 0.6, vals.last() * 0.7 + y))
    line(..pts, stroke: (if col == accent { 1.6pt } else { 1.1pt }) + col)
  }
  for t in range(5) {
    line((t * T, 0.9), (t * T, -4 * 1.3 - 0.2), stroke: (paint: luma(190), thickness: 0.5pt, dash: "dotted"))
    lab((t * T, -4 * 1.3 - 0.3), [$t = #t$], anchor: "north", size: 6.5pt)
  }
  lab((2 * T, -4 * 1.3 + 0.95), [输出短暂地变成 0], col: accent, anchor: "south", size: 7pt)
})
