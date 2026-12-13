// 第 1 步：长度不记在任何地方，所以每问一次长度就要重走一遍。把问长度放进循环条件，
// 线性的代价就变成平方的。两个字节数由 ../code/w1.c 在 4096 字节的键上测得。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let x0 = 2.4
  let w = 5.6
  content((0, 3.95), anchor: "west", small[一个 4096 字节的键])
  rect((x0, 3.7), (x0 + w, 4.2), stroke: 0.7pt + ink, fill: grey)
  rect((x0 + w, 3.7), (x0 + w + 0.42, 4.2), stroke: 1pt + accent, fill: accent.lighten(86%))
  content((x0 + w / 2, 3.95), small[4096 个字节])
  content((x0 + w + 0.21, 3.95), mono(text(fill: accent)[\\0]))
  content((x0 + w + 0.6, 3.95), anchor: "west",
    small[长度不记在任何地方，\ 只能一路走到这个零])

  // 写法甲：每一轮都重新数一遍
  content((0, 2.95), anchor: "west", small[把长度数在\ 循环条件里])
  for k in range(5) {
    let y = 3.15 - k * 0.22
    line((x0, y), (x0 + w + 0.42, y), stroke: 0.5pt + warn, mark: arrow(warn))
  }
  content((x0 + w / 2, 2.0), anchor: "north",
    small(text(fill: warn)[这样的一趟要走 4097 次，共扫过 16785409 个字节，实测 9.7 毫秒]))

  // 写法乙：只数一遍
  content((0, 1.3), anchor: "west", small[长度先数一遍\ 存进变量])
  line((x0, 1.3), (x0 + w + 0.42, 1.3), stroke: 0.9pt + accent, mark: arrow(accent))
  content((x0 + w / 2, 1.15), anchor: "north",
    small(text(fill: accent)[只走一趟，扫过 4097 个字节，实测 1.1 毫秒]))
})
