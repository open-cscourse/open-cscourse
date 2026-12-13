// 编译器的三段式结构，以及本节四个小节各自负责哪一段。蓝色是本小节讲的部分。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let ar = arrow(accent)
  // 三段加上汇编与链接
  unit(draw, (0, 1.2), (2.9, 3.0), small[*前端*\ 词法分析\ 语法分析\ 语义分析], new: true)
  unit(draw, (3.4, 1.2), (5.8, 3.0), small[*中端*\ 中间表示\ 与它上面的\ 各种优化])
  unit(draw, (6.3, 1.2), (9.0, 3.0), small[*后端*\ 指令选择\ 寄存器分配\ 指令调度])
  unit(draw, (9.5, 1.2), (11.9, 3.0), small[*汇编与链接*\ 汇编器\ 符号解析\ 重定位])
  for x in (2.9, 5.8, 9.0) { line((x, 2.1), (x + 0.5, 2.1), stroke: 1pt + accent, mark: ar) }
  // 各段之间流动的东西
  content((3.15, 3.2), anchor: "south", tiny(text(fill: accent)[语法树]))
  content((6.05, 3.2), anchor: "south", tiny(text(fill: accent)[中间表示]))
  content((9.25, 3.2), anchor: "south", tiny(text(fill: accent)[汇编]))
  // 两端
  content((-0.2, 2.1), anchor: "east", small[源\ 代码])
  content((12.1, 2.1), anchor: "west", small[可执\ 行文件])
  // 小节归属
  for (a, b, t) in ((0, 2.9, [小节 1]), (3.4, 5.8, [小节 2]), (6.3, 9.0, [小节 3]),
                    (9.5, 11.9, [小节 4])) {
    line((a, 0.9), (b, 0.9), stroke: 0.8pt + ink.lighten(40%))
    content(((a + b) / 2, 0.8), anchor: "north", tiny(t))
  }
})
