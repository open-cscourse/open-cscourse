// 可重构数据流架构：计算单元与存储单元交织成一张网格，编译器在运行以前就把算子放好、把线连好。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左：计算单元与存储单元交织的网格，边缘是通往片外的地址生成与合并单元
  let w = 0.92
  let h = 0.56
  let px(c) = 0.8 + c * 1.08
  let py(r) = 4.5 - r * 0.8
  let lit = ((0, 0), (1, 0), (1, 1), (2, 1), (3, 1), (3, 2), (4, 2))
  for r in range(4) {
    for c in range(5) {
      let on = lit.contains((c, r))
      rect((px(c), py(r)), (px(c) + w, py(r) + h), radius: 0.08,
        stroke: (if on { 1pt + accent } else { 0.6pt + ink }),
        fill: if on { accent.lighten(72%) } else { luma(238) })
      content((px(c) + w / 2, py(r) + h / 2),
        text(size: 5.5pt)[#if calc.rem(r + c, 2) == 0 [计算] else [存储]])
    }
  }
  // 被点亮的那条链路，箭头只走相邻单元之间的缝隙
  let hop(c0, r0, c1, r1) = {
    if r0 == r1 {
      line((px(calc.min(c0, c1)) + w, py(r0) + h / 2), (px(calc.max(c0, c1)), py(r0) + h / 2),
        stroke: 1.2pt + accent.darken(10%), mark: arrow(accent.darken(10%)))
    } else {
      line((px(c0) + w / 2, py(calc.max(r0, r1)) + h), (px(c0) + w / 2, py(calc.min(r0, r1))),
        stroke: 1.2pt + accent.darken(10%), mark: arrow(accent.darken(10%)))
    }
  }
  hop(0, 0, 1, 0); hop(1, 0, 1, 1); hop(1, 1, 2, 1)
  hop(2, 1, 3, 1); hop(3, 1, 3, 2); hop(3, 2, 4, 2)
  unit(draw, (0.0, 1.45), (0.68, 2.55), text(size: 5.5pt)[地址\ 生成\ 与合\ 并])
  unit(draw, (5.4, 1.45), (6.08, 2.55), text(size: 5.5pt)[地址\ 生成\ 与合\ 并])
  unit(draw, (0.8, 1.45), (5.2, 1.95), small[片外存储与输入输出])
  line((0.34, 2.7), (0.34, 3.7), stroke: 0.8pt + ink, mark: arrow(ink))
  line((5.74, 3.7), (5.74, 2.7), stroke: 0.8pt + ink, mark: arrow(ink))
  content((3.1, 1.1), text(size: 5.5pt)[算子放在哪个单元上、单元之间怎样连线，在运行以前就已经定好])
})
