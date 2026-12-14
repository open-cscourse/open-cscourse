// 第 3 步：聚集的代价由下标的局部性决定。左边是三种下标分布，右边是实测的每元素纳秒数，
// 数字由 ../code/m3.c 测得（一条线程）。
#import "common.typ": *
#show: base
#let ns = (1.14, 1.31, 13.65)
#let names = ([顺序], [分块随机], [完全随机])
#canvas(length: 1cm, {
  import draw: *
  let w = 0.36
  let src = (0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11)
  // 三幅小图：下标表指向数据数组
  let tgt = ((4, 5, 6, 7), (3, 6, 4, 7), (9, 1, 11, 5))
  for k in range(3) {
    let y = 4.05 - k * 1.25
    cells(draw, 0.6, y, 12, w, 0.3)
    for i in range(4) {
      let xf = 0.6 + (i + 4) * w + w / 2
      let xt = 0.6 + tgt.at(k).at(i) * w + w / 2
      line((xf, y - 0.34), (xt, y), stroke: 0.6pt + (if k == 2 { warn } else { accent }),
        mark: arrow(if k == 2 { warn } else { accent }))
    }
    cells(draw, 0.6 + 4 * w, y - 0.64, 4, w, 0.3,
      fills: (if k == 2 { warn.lighten(88%) } else { accent.lighten(88%) },) * 4)
    content((0.45, y + 0.15), anchor: "east", tiny(names.at(k)))
  }
  content((0.6 + 6 * w, 4.5), anchor: "south", small[下标表指向 32 MiB 的数据数组])
  // 右：条形图
  let bx = 7.3
  let x(v) = bx + v * 0.42
  for k in range(3) {
    let y = 3.95 - k * 0.85
    rect((x(0), y), (x(ns.at(k)), y + 0.4), stroke: 0.8pt + (if k == 2 { warn } else { accent }),
      fill: (if k == 2 { warn } else { accent }).lighten(72%))
    content((x(ns.at(k)) + 0.12, y + 0.2), anchor: "west", tiny[#ns.at(k) ns])
    content((x(0) - 0.12, y + 0.2), anchor: "east", tiny(names.at(k)))
  }
  line((x(0), 1.55), (x(14.2), 1.55), stroke: 0.8pt + ink, mark: arrow(ink))
  for v in (0, 5, 10) {
    line((x(v), 1.55), (x(v), 1.47), stroke: 0.7pt + ink)
    content((x(v), 1.43), anchor: "north", tiny[#v])
  }
  content((x(7), 1.2), anchor: "north", small[每个元素多少纳秒])
  content((0, 0.5), anchor: "north-west", box(width: 13.8cm, small[
    同一段代码、同一个规模，只换下标的分布：顺序递增 1.14 纳秒，在本元素所在的 4 KiB
    块内随机 1.31 纳秒，在整个 32 MiB 里完全随机 13.65 纳秒。
    这 12 倍全部来自访存，前两种都命中缓存，完全随机则几乎每次都要取一整个缓存行
    而只用其中四个字节。判断一次聚集贵不贵要看下标的局部性，不要看深度。]))
})
