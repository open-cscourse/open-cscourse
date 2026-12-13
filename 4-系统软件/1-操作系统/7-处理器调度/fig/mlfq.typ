// 第 3 步：多级反馈队列。时间片逐级加倍，用完就降一级（红色），主动让出则留在原级，
// 每隔 100 毫秒把所有任务提回最高级（蓝色）。标“钻”的那个任务在时间片用完前让出一次，
// 于是永远留在最高级。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let qs = ("4 毫秒", "8 毫秒", "16 毫秒", "32 毫秒")
  for i in range(4) {
    let y = 2.9 - i * 0.78
    rect((0, y), (4.2, y + 0.56), radius: 0.08, stroke: 0.9pt + ink, fill: grey)
    content((-0.12, y + 0.28), anchor: "east", small[第 #(i) 级])
    content((4.08, y + 0.28), anchor: "east", small[时间片 #qs.at(i)])
    if i < 3 {
      line((4.6, y + 0.12), (4.6, y - 0.6), stroke: (paint: warn, thickness: 0.9pt), ..arrow(warn))
    }
  }
  content((4.75, 1.75), anchor: "west", small(text(fill: warn, [用完时间片\ 就降一级])))
  line((-1.05, 0.68), (-1.05, 3.18), stroke: (paint: accent, thickness: 1pt), ..arrow(accent))
  content((-1.15, 1.95), anchor: "east", small(text(fill: accent, [每 100 毫秒\ 全部提回])))
  let task(x, y, body, c) = {
    circle((x, y + 0.28), radius: 0.2, stroke: 0.8pt + c, fill: c.lighten(80%))
    content((x, y + 0.28), text(size: 6pt, fill: c, body))
  }
  task(0.45, 2.9, [交], accent)
  task(1.0, 2.9, [钻], warn)
  task(0.45, 0.56, [长], ink)
  task(1.0, 0.56, [长], ink)
})
