// 性质测试随机结构化证伪与最小失败反例自动收缩流程图。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0.2), (17.3, 5.4), radius: 0.14, stroke: 0.85pt + ink, fill: grey.lighten(58%))
  content((8.65, 4.92), anchor: "center", [性质测试随机生成与最小失败反例收缩 (Shrinking)])

  unit(draw, (0.4, 1.45), (4.1, 4.15),
    tiny[声明通用不变量\ \ 编解码往返恒等律\ `dec(enc(x)) == x`\ 覆盖全体合法输入],
    new: true)

  unit(draw, (4.65, 1.45), (8.45, 4.15),
    tiny[随机结构化生成\ \ 撞出 28 元素失败例\ `[7, 7, ..., 4, 2]`\ 含大量无关噪声],
    bg: bad.lighten(92%), c: bad)

  unit(draw, (9.0, 1.45), (12.85, 4.15),
    tiny[贪心收缩引擎\ \ 折半删减无关片段\ 并将正整数向 `0` 归约\ 仅保留仍失败候选],
    bg: white, c: accent)

  unit(draw, (13.4, 1.45), (16.9, 4.15),
    tiny[收敛极小反例\ \ `[0, 0, ..., 0]`\ 恰好 9 个连续 `0`\ 直指上限 8 截断],
    bg: okcol.lighten(92%), c: okcol)

  line((4.13, 2.8), (4.62, 2.8), stroke: 0.85pt + ink, mark: arrow(ink))
  line((8.48, 2.8), (8.97, 2.8), stroke: 0.85pt + bad, mark: arrow(bad))
  line((12.88, 2.8), (13.37, 2.8), stroke: 0.85pt + okcol, mark: arrow(okcol))

  content((8.65, 0.68), anchor: "center", tiny[再删任一元素变 8 个 `0` 即恢复通过，自动完成最小复现提炼])
})
