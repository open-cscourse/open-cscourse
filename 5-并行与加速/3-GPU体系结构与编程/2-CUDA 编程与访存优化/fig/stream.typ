// 第 5 步：把一次拷贝加一次计算切成四份放进四个流。上面是串行，下面是重叠之后。
// 这是按公式画出来的示意，不是实测：拷入、计算、拷出各占 3、6、3 份时间，重叠后
// 总时间从 12 降到 6 + 6/4 = 7.5。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let u = 0.95                                        // 一份时间画多宽
  let bar(x, w, y, body, col) = {
    rect((x * u, y), (x * u + w * u, y + 0.42), stroke: 0.4pt + col.darken(10%),
      radius: 0.04, fill: col.lighten(70%))
    content((x * u + w * u / 2, y + 0.21), tiny(body))
  }
  content((-0.15, 3.3), anchor: "west", small[一个流：拷进去、算、拷回来])
  bar(0, 3, 2.75, [拷入], gold)
  bar(3, 6, 2.75, [核函数], accent)
  bar(9, 3, 2.75, [拷回], gold)
  content((12 * u + 0.15, 2.96), anchor: "west", tiny[12])

  content((-0.15, 2.3), anchor: "west", small[四个流，每个流拿四分之一的数据])
  content((-0.15, 1.75), anchor: "east", tiny[拷入引擎])
  content((-0.15, 1.25), anchor: "east", tiny[流多处理器])
  content((-0.15, 0.75), anchor: "east", tiny[拷回引擎])
  for i in range(4) {
    bar(0.75 * i, 0.75, 1.6, [], gold)
    bar(0.75 + 1.5 * i, 1.5, 1.1, [#(i + 1)], accent)
    bar(2.25 + 1.5 * i, 0.75, 0.6, [], gold)
  }
  line((0, 0.4), (7.5 * u, 0.4), stroke: 0.5pt + ink)
  content((7.5 * u + 0.15, 0.4), anchor: "west", tiny[7.5])
  content((0, 0.1), anchor: "north-west", tiny[
    稳态下长的那一项被占满，短的那一项只剩下头尾各一份露在外面，
    于是总时间约为 $max(t_T, t_E) + min(t_T, t_E) \/ n$。])
})
