#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 3.25), (17.2, 8.35), radius: 0.14, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((8.6, 7.92), anchor: "center", [跨时钟域同步链与格雷码异步队列])

  line((8.6, 3.50), (8.6, 7.50), stroke: (paint: bad, thickness: 0.9pt, dash: "dashed"))

  boxnode(draw, (0.45, 5.65), (5.25, 7.35),
    [写域 `clk_w`\ #small[`wbin` 转格雷码\ 寄存直驱跨域]],
    bg: accent.lighten(90%), c: accent)

  boxnode(draw, (5.95, 5.65), (11.25, 7.35),
    [两级触发器链\ #small[衰减亚稳态\ 同步写指针]],
    bg: bad.lighten(92%), c: bad)

  boxnode(draw, (11.95, 5.65), (16.75, 7.35),
    [读域 `clk_r`\ #small[比对写指针判空\ 读指针回传]],
    bg: okcol.lighten(90%), c: okcol)

  line((5.25, 6.50), (5.95, 6.50), stroke: 0.85pt + accent, mark: arrow(accent))
  line((11.25, 6.50), (11.95, 6.50), stroke: 0.85pt + bad, mark: arrow(bad))

  boxnode(draw, (0.45, 3.60), (8.10, 5.15),
    [双口存储阵列\ #small[`clk_w` 写入，`clk_r` 读出]],
    bg: white, c: ink)

  boxnode(draw, (9.10, 3.60), (16.75, 5.15),
    [反向两级同步链\ #small[同步读格雷码判满]],
    bg: white, c: accent)

  boxnode(draw, (0, 0.20), (8.35, 2.85),
    [二进制多位同翻撕裂\ #small[0111 至 1000 四位齐翻\ 偏斜产生 14 种伪指针]],
    bg: bad.lighten(93%), c: bad)

  boxnode(draw, (8.85, 0.20), (17.20, 2.85),
    [格雷码单比特翻转\ #small[每步仅 1 位跳变，遇亚稳态\ 仅落回旧值或新值（零伪值）]],
    bg: okcol.lighten(92%), c: okcol)
})
