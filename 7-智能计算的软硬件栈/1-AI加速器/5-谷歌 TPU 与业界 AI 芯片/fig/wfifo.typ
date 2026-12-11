// 第 1 步：权重便笺换成四级深的先进先出队列，以及两种块次序下权重被取几遍。
// 条数与拍数由 ../code/t1.c 测得。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let ab = arrow(accent)
  // 上半：权重通路
  unit(draw, (0, 0.2), (1.7, 1.2), [片外\ 权重存储])
  for i in range(4) {
    rect((2.4 + i * 0.62, 0.4), (2.4 + i * 0.62 + 0.52, 1.0),
      stroke: 0.9pt + accent, fill: accent.lighten(88%))
  }
  content((2.4 + 4 * 0.62 / 2, 1.1), anchor: "south", text(size: 6pt, fill: accent)[
    权重队列，四级深])
  line((1.7, 0.7), (2.4, 0.7), stroke: 1pt + accent, mark: ab)
  for i in range(2) {
    rect((5.6 + i * 0.6, 0.4), (5.6 + i * 0.6 + 0.5, 1.0), stroke: 0.9pt + accent,
      fill: accent.lighten(if i == 0 { 60% } else { 88% }))
  }
  content((6.2, 1.1), anchor: "south", text(size: 6pt, fill: accent)[两组权重寄存器])
  line((4.9, 0.7), (5.6, 0.7), stroke: 1pt + accent, mark: ab)
  unit(draw, (7.2, 0.0), (8.6, 1.4), [256×256\ 阵列])
  line((6.8, 0.7), (7.2, 0.7), stroke: 1pt + accent, mark: ab)
  content((2.0, -0.1), anchor: "north-west", small[
    队列深度为 1 时阵列为等权重停了 30050 拍，四级深时只剩 128 拍])
  // 下半：两种次序
  let row(y, name, cells, note) = {
    content((-0.1, y + 0.22), anchor: "east", small(name))
    for (i, (lab, col)) in cells.enumerate() {
      rect((i * 0.76, y), (i * 0.76 + 0.7, y + 0.45), fill: col, stroke: 0.4pt + ink)
      content((i * 0.76 + 0.35, y + 0.22), text(size: 5.5pt, lab))
    }
    content((cells.len() * 0.76 + 0.15, y + 0.22), anchor: "west", small(note))
  }
  let w0 = accent.lighten(80%)
  let w1 = accent.lighten(45%)
  row(-1.4, [输出驻留], ((
    [权重0\ 位置0], w0), ([权重1\ 位置0], w1), ([权重2\ 位置0], w0), ([权重3\ 位置0], w1),
    ([权重4\ 位置0], w0), ([权重5\ 位置0], w1)),
    [每条指令换一块权重，72 次移入共 4260 拍])
  row(-2.3, [权重驻留], ((
    [权重0\ 位置0], w0), ([权重0\ 位置1], w0), ([权重0\ 位置2], w0), ([权重0\ 位置3], w0),
    ([权重1\ 位置0], w1), ([权重1\ 位置1], w1)),
    [一块权重供四块位置使用，18 次移入共 1020 拍])
  content((-1.5, -2.8), anchor: "north-west", small[
    队列只能顺序读出，所以它配得上的是下面那种次序。])
})
