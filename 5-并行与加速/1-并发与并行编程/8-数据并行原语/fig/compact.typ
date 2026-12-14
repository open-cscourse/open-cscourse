// 第 4 步：紧致化的三趟与融合之后的两趟，以及四种写法的实测时间，数字由 ../code/m4.c 测得。
#import "common.typ": *
#show: base
#let bars = (49.0, 71.0, 33.3, 64.2, 28.8)
#let bl = ([手写一重循环], [三趟，一条线程], [三趟，四条线程], [两趟，一条线程], [两趟，四条线程])
#canvas(length: 1cm, {
  import draw: *
  let w = 0.42
  let a = (0.7, 0.2, 0.9, 0.6, 0.1, 0.8, 0.3, 0.7)
  let f = (1, 0, 1, 1, 0, 1, 0, 1)
  let pos = (0, 1, 1, 2, 3, 3, 4, 4)
  let row(y, lab, vals, fills) = {
    content((0.5, y + 0.17), anchor: "east", tiny(lab))
    for i in range(8) {
      rect((0.6 + i * w, y), (0.6 + i * w + w, y + 0.34), stroke: 0.6pt + ink,
        fill: fills.at(i))
      content((0.6 + i * w + w / 2, y + 0.17), tiny(vals.at(i)))
    }
  }
  row(3.5, [输入 a], a.map(v => [#v]), (grey,) * 8)
  row(2.75, [映射出标志 flag], f.map(v => [#v]), f.map(v => if v == 1 {
    accent.lighten(85%) } else { luma(245) }))
  row(2.0, [扫描出位置 pos], pos.map(v => [#v]), (accent.lighten(92%),) * 8)
  for i in range(8) {
    if f.at(i) == 1 {
      line((0.6 + i * w + w / 2, 2.0), (0.6 + pos.at(i) * w + w / 2, 1.59),
        stroke: 0.55pt + accent, mark: arrow(accent))
    }
  }
  row(1.25, [散布出输出], ([0.7], [0.9], [0.6], [0.8], [0.7], [ ], [ ], [ ]),
    (accent.lighten(85%),) * 5 + (luma(248),) * 3)
  content((0.6 + 8 * w + 0.3, 2.37), anchor: "west", box(width: 3.4cm, tiny[
    把扫描的下行与散布并成一趟，就省掉了 pos 这个中间数组，
    以及对它的一次写和一次读。]))
  // 条形图
  let bx = 9.3
  let x(v) = bx + v * 0.044
  for k in range(5) {
    let y = 3.6 - k * 0.52
    let c = if k == 0 { ink } else { accent }
    rect((x(0), y), (x(bars.at(k)), y + 0.34), stroke: 0.8pt + c,
      fill: if k == 0 { luma(215) } else { accent.lighten(if calc.rem(k, 2) == 1 {
        88% } else { 68% }) })
    content((x(bars.at(k)) + 0.1, y + 0.17), anchor: "west", tiny[#bars.at(k) ms])
    content((x(0) - 0.12, y + 0.17), anchor: "east", tiny(bl.at(k)))
  }
  line((x(0), 0.9), (x(80), 0.9), stroke: 0.8pt + ink, mark: arrow(ink))
  for v in (0, 25, 50, 75) {
    line((x(v), 0.9), (x(v), 0.82), stroke: 0.7pt + ink)
    content((x(v), 0.78), anchor: "north", tiny[#v])
  }
  content((x(40), 0.46), anchor: "north", small[毫秒])
  content((0, 0.2), anchor: "north-west", box(width: 13.5cm, small[
    原语式写法在一条线程上必然更慢，多出来的是重复的遍历与两个各 32 MiB 的中间数组；
    换来的是这段代码与划分、线程数乃至后端无关，而手写的那个游标是一条贯穿全程的依赖链，
    换到哪里都并行不了。直方图是同一类组合：映射出格号，排序，再扫描出每格的起止下标。]))
})
