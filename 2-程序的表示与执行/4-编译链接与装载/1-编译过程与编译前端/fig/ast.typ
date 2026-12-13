// 第 2 步：2 + 3 * 4 - 10 / 5 建出来的抽象语法树。
// 树由 ../code/m2.c 实际打印出来，形状与这里一致。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let node(p, body, new: false) = {
    circle(p, radius: 0.33, stroke: 1pt + if new { accent } else { ink },
      fill: if new { accent.lighten(88%) } else { grey })
    content(p, small(body))
  }
  let edge(a, b) = line(a, b, stroke: 0.8pt + ink.lighten(30%))
  // 先画边再画结点，否则边会压在结点上
  for (a, b) in (((3.0, 3.4), (1.6, 2.3)), ((3.0, 3.4), (4.4, 2.3)),
                 ((1.6, 2.3), (0.7, 1.2)), ((1.6, 2.3), (2.5, 1.2)),
                 ((4.4, 2.3), (3.8, 1.2)), ((4.4, 2.3), (5.0, 1.2)),
                 ((2.5, 1.2), (1.9, 0.1)), ((2.5, 1.2), (3.1, 0.1))) { edge(a, b) }
  node((3.0, 3.4), raw("-"), new: true)        // 根是减法：最后一步做的运算
  node((1.6, 2.3), raw("+"))
  node((4.4, 2.3), raw("/"))
  node((0.7, 1.2), [2])
  node((2.5, 1.2), raw("*"))
  node((3.8, 1.2), [10])
  node((5.0, 1.2), [5])
  node((1.9, 0.1), [3])
  node((3.1, 0.1), [4])
  content((3.0, 3.85), anchor: "south", tiny(text(fill: accent)[主运算符在根上]))
})
