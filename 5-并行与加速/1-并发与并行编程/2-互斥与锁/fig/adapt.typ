// 第 5 步：混合负载上纯自旋、普通互斥量与自适应互斥量的吞吐。线程多于处理器时
// 纯自旋掉一半，自适应没有跟着掉。数据由 ../code/m5.c 测得。
#import "common.typ": *
#show: base
#let data = ((2, 437.56, 352.92, 372.43), (4, 425.71, 365.52, 363.84), (8, 209.79, 413.78, 414.82))
#canvas(length: 1cm, {
  import draw: *
  content((0, 4.2), anchor: "north-west", small[每秒加解锁次数（千次）])
  line((-0.1, 0), (9.6, 0), stroke: 0.8pt + ink)
  let cols = ((warn, [纯自旋]), (ink, [普通互斥量]), (accent, [自适应互斥量]))
  for (g, d) in data.enumerate() {
    for k in range(3) {
      let v = d.at(k + 1)
      let bx = g * 3.1 + k * 0.85
      let h = v / 440.0 * 3.2
      rect((bx, 0), (bx + 0.7, h), fill: cols.at(k).at(0).lighten(72%),
        stroke: 0.8pt + cols.at(k).at(0))
      content((bx + 0.35, h + 0.08), anchor: "south", tiny[#v])
    }
    content((g * 3.1 + 1.27, -0.15), anchor: "north", tiny[#d.at(0) 条线程])
  }
  for (k, c) in cols.enumerate() {
    let y = 3.9 - k * 0.42
    rect((10.1, y), (10.5, y + 0.26), fill: c.at(0).lighten(72%), stroke: 0.8pt + c.at(0))
    content((10.65, y + 0.13), anchor: "west", tiny(c.at(1)))
  }
  content((0, -0.75), anchor: "north-west", note(11.5)[
    线程不多于处理器时自旋赢两成四，自适应补回其中约四分之一；
    线程多于处理器时自旋只剩一半，而自适应与普通互斥量齐平，没有跟着掉下去。])
})
