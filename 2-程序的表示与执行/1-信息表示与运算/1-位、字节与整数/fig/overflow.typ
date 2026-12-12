// 无符号越界是回绕，有符号越界是未定义行为，后者的后果由编译选项决定。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 无符号：走到头就回到起点
  content((0, 5.6), anchor: "west", small[无符号])
  rect((1.5, 5.35), (6.5, 5.8), radius: 0.05, stroke: 0.8pt + accent, fill: accent.lighten(88%))
  content((1.75, 5.57), anchor: "west", mono("0"))
  content((6.25, 5.57), anchor: "east", mono("4294967295"))
  line((6.5, 5.35), (6.5, 5.0), (1.5, 5.0), (1.5, 5.35),
    mark: arrow(accent), stroke: 0.8pt + accent)
  content((4.0, 4.95), anchor: "north",
    small(text(fill: accent)[再加 1 回到 0，标准明文规定按 #sym.space $2^32$ 取模]))

  // 有符号：走到头就掉出去
  content((0, 4.0), anchor: "west", small[有符号])
  rect((1.5, 3.75), (6.5, 4.2), radius: 0.05, stroke: 0.8pt + ink, fill: grey)
  content((1.75, 3.97), anchor: "west", mono("-2147483648"))
  content((6.25, 3.97), anchor: "east", mono("2147483647"))
  line((6.5, 3.97), (7.3, 3.97), mark: arrow(warn), stroke: 0.8pt + warn)
  rect((7.4, 3.72), (9.4, 4.22), radius: 0.05, stroke: 0.9pt + warn, fill: warn.lighten(88%))
  content((8.4, 3.97), small(text(fill: warn)[未定义行为]))
  content((1.5, 3.65), anchor: "north-west",
    small[标准没有说结果是什么，也没有说程序还会不会按写下来的样子运行])

  // 同一段代码在四种选项下的实测结果
  let rows = (
    ("默认选项，不开优化", "x + 1 > x 恒为 1；乘 2 的循环 31 步后停", false),
    ("默认选项，-O1 及以上", "x + 1 > x 恒为 1；乘 2 的循环一直不停", false),
    ("加上 -fwrapv", "x + 1 > x 给出 0；乘 2 的循环 31 步后停", true),
    ("加上溢出消毒器", "报出两次溢出，已被折掉的那一次报不出来", true),
  )
  for (k, (opt, got, good)) in rows.enumerate() {
    let y = 2.75 - k * 0.6
    rect((1.5, y), (4.6, y + 0.48), radius: 0.05, stroke: 0.6pt + ink, fill: grey)
    content((1.65, y + 0.24), anchor: "west", small(opt))
    rect((4.9, y), (10.4, y + 0.48), radius: 0.05,
      stroke: 0.7pt + (if good { accent } else { warn }),
      fill: if good { accent.lighten(90%) } else { warn.lighten(92%) })
    content((5.05, y + 0.24), anchor: "west",
      small(text(fill: if good { accent } else { warn }, got)))
    line((4.6, y + 0.24), (4.9, y + 0.24), mark: arrow(ink), stroke: 0.5pt + ink)
  }
  content((0, 2.99), anchor: "west", small[实测])
})
