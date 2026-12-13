// 第 6 步：优先级反转。三条实时线程绑在同一个核上，低优先级的拿着锁，中优先级的只管空转。
// 上半没有优先级继承，高优先级的那条被拖了一整秒；下半打开继承，持锁者被提到高优先级
// （深蓝），只拖了 0.2 秒，正好是临界区本身要算的时间。数字由 ../code/rt.c 在本机测得。
#import "common.typ": *
#show: base
#let u = 3.0                               // 每秒画多宽
#canvas(length: 1cm, {
  import draw: *
  let bar(y, a, b, c, body) = {
    rect((a * u, y), (b * u, y + 0.38), radius: 0.05, stroke: 0.7pt + ink, fill: c)
    if body != none { content(((a + b) / 2 * u, y + 0.19), text(size: 6pt, body)) }
  }
  let lanes(y0, names) = {
    for (i, nm) in names.enumerate() { content((-0.12, y0 + 0.19 - i * 0.5), anchor: "east", small(nm)) }
  }
  content((-1.35, 3.72), anchor: "west", small[不打开优先级继承])
  lanes(3.0, ([高优先级], [中优先级], [低优先级，持锁]))
  bar(2.0, 0.0, 0.03, accent.lighten(70%), none)
  bar(2.5, 0.03, 1.03, grey, [中优先级一直在算])
  bar(2.0, 1.03, 1.23, accent.lighten(70%), none)
  bar(3.0, 1.23, 1.33, warn.lighten(55%), none)
  line((0.03 * u, 3.19), (1.23 * u, 3.19),
    stroke: (paint: warn, thickness: 0.8pt), mark: (symbol: "|", fill: warn, scale: 0.5))
  content((0.63 * u, 3.27), anchor: "south", small(text(fill: warn, [被挡住 1.00 秒])))

  content((-1.35, 1.97), anchor: "west", small[打开优先级继承])
  lanes(1.25, ([高优先级], [中优先级], [低优先级，持锁]))
  bar(0.25, 0.0, 0.03, accent.lighten(70%), none)
  bar(0.25, 0.03, 0.23, accent.lighten(35%), none)
  bar(1.25, 0.23, 0.33, accent.lighten(70%), none)
  bar(0.75, 0.33, 1.33, grey, [中优先级这时才轮到])
  line((0.03 * u, 1.44), (0.23 * u, 1.44),
    stroke: (paint: accent, thickness: 0.8pt), mark: (symbol: "|", fill: accent, scale: 0.5))
  content((0.13 * u, 1.52), anchor: "south", small(text(fill: accent, [0.20 秒])))
  content((0.26 * u, 0.44), anchor: "west", small(text(fill: accent, [持锁者被提到高优先级])))

  line((0, -0.1), (1.4 * u, -0.1), stroke: 0.7pt + ink)
  for t in (0.0, 0.5, 1.0) {
    line((t * u, -0.14), (t * u, -0.06), stroke: 0.6pt + ink)
    content((t * u, -0.2), anchor: "north", small(str(t)))
  }
  content((0.7 * u, -0.46), anchor: "north", small[时刻（秒）])
})
