// 光栅化的两件事：用三条边函数判断采样点在不在三角形里，以及按块层次遍历。
// 左边每个采样点各求三次边函数，右边先整块判一次，整块在外就不必逐点判。
#import "common.typ": *
#show: base
#let P = ((0.6, 0.5), (4.3, 1.2), (2.0, 3.9))
#canvas(length: 1cm, {
  import draw: *
  // 左：边函数与点采样
  content((2.4, 4.3), anchor: "south", small[点采样：三条边函数同时判“内”])
  for gx in range(10) {
    for gy in range(9) {
      let x = 0.25 + gx * 0.45
      let y = 0.25 + gy * 0.45
      // 边函数符号：叉积
      let inside = true
      for k in range(3) {
        let a = P.at(k)
        let b = P.at(calc.rem(k + 1, 3))
        let e = (x - a.at(0)) * (b.at(1) - a.at(1)) - (y - a.at(1)) * (b.at(0) - a.at(0))
        if e > 0 { inside = false }
      }
      circle((x, y), radius: 0.075, fill: if inside { accent } else { luma(200) }, stroke: none)
    }
  }
  line(P.at(0), P.at(1), P.at(2), close: true, stroke: 1pt + ink)
  content((P.at(0).at(0) - 0.1, P.at(0).at(1) - 0.1), anchor: "north-east", tiny[$P_0$])
  content((P.at(1).at(0) + 0.1, P.at(1).at(1)), anchor: "west", tiny[$P_1$])
  content((P.at(2).at(0), P.at(2).at(1) + 0.1), anchor: "south", tiny[$P_2$])
  content((0.1, -0.05), anchor: "north-west", small[
    $E_i (x, y) = (x - X_i) d Y_i - (y - Y_i) d X_i$，三条同号即被覆盖；\
    它是线性的，向右一格只要加 $A_i$，向上一格只要加 $B_i$。])
  // 右：层次遍历
  let ox = 6.6
  content((ox + 2.4, 4.3), anchor: "south", small[层次遍历：先整块判，再逐点判])
  for bx in range(5) {
    for by in range(4) {
      let x0 = ox + 0.1 + bx * 0.92
      let y0 = 0.15 + by * 0.95
      // 块的四角是否都在三角形外
      let any_in = false
      let all_in = true
      for cx in (0.1, 0.8) {
        for cy in (0.1, 0.85) {
          let x = x0 + cx
          let y = y0 + cy
          let ins = true
          for k in range(3) {
            let a = P.at(k)
            let b = P.at(calc.rem(k + 1, 3))
            let e = (x - ox - a.at(0)) * (b.at(1) - a.at(1)) - (y - a.at(1)) * (b.at(0) - a.at(0))
            if e > 0 { ins = false }
          }
          if ins { any_in = true } else { all_in = false }
        }
      }
      rect((x0, y0), (x0 + 0.88, y0 + 0.9),
        stroke: 0.5pt + if any_in { accent } else { luma(190) },
        fill: if all_in { accent.lighten(72%) } else if any_in { accent.lighten(90%) }
          else { luma(243) })
      if not any_in { content((x0 + 0.44, y0 + 0.45), tiny(text(fill: warn)[整块退出])) }
    }
  }
  line((ox + P.at(0).at(0), P.at(0).at(1)), (ox + P.at(1).at(0), P.at(1).at(1)),
    (ox + P.at(2).at(0), P.at(2).at(1)), close: true, stroke: 1pt + ink)
  content((ox + 0.1, -0.05), anchor: "north-west", small[
    整块在外就整块跳过，整块在内就跳过逐点判断。\
    这个“先按块判一次、再按点判”的形状，后面会以线程束的名义再出现一次。])
})
