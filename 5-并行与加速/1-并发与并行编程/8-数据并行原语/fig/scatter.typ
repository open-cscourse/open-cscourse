// 第 3 步：散布遇到冲突时的三种办法，以及它们的实测代价（每元素纳秒），
// 数字由 ../code/m3.c 测得，序列 2^23 个元素，目标 256 个计数器。
#import "common.typ": *
#show: base
#let p1 = (6.94, 0.79, 0.68)
#let p4 = (16.53, 0.61, 0.49)
#let names = ([原子加], [私有副本], [分段归约])
#canvas(length: 1cm, {
  import draw: *
  let w = 0.4
  // 左上：原子加，两条线程抢同一个计数器
  let cbox(x, y, lab, c) = {
    rect((x, y), (x + w, y + 0.34), stroke: 0.7pt + c, fill: c.lighten(88%))
    content((x + w / 2, y + 0.17), tiny(lab))
  }
  // 情形一
  content((0.15, 3.9), anchor: "west", small(text(fill: warn)[原子加：几条线程抢同一行]))
  for i in range(4) { cbox(0.3 + i * w, 3.1, [ ], ink) }
  for i in range(4) { cbox(1.9 + i * w, 3.1, [ ], ink) }
  for i in range(3) { cbox(1.1 + i * w, 2.3, [ ], warn) }
  for (sx, tx) in ((0.5, 1.3), (1.3, 1.7), (2.1, 1.5), (2.9, 1.7)) {
    line((sx, 3.1), (tx, 2.64), stroke: 0.6pt + warn, mark: arrow(warn))
  }
  content((3.6, 2.47), anchor: "west", tiny(text(fill: warn)[缓存行在核之间来回搬]))
  // 情形二
  content((0.15, 1.85), anchor: "west", small[私有副本：各写各的，最后合并])
  for i in range(3) { cbox(1.1 + i * w, 1.1, [ ], accent) }
  for i in range(3) { cbox(2.7 + i * w, 1.1, [ ], accent) }
  for (sx, tx) in ((0.5, 1.3), (1.3, 1.7), (2.1, 2.9), (2.9, 3.3)) {
    line((sx, 0.9), (tx, 1.1), stroke: 0.6pt + accent, mark: arrow(accent))
  }
  for i in range(4) { cbox(0.3 + i * w, 0.56, [ ], ink) }
  content((4.4, 1.27), anchor: "west", tiny[合并 $p$ 份])
  // 右：条形图
  let bx = 7.6
  let x(v) = bx + v * 0.33
  for k in range(3) {
    let y = 3.6 - k * 1.0
    rect((x(0), y + 0.42), (x(p1.at(k)), y + 0.78), stroke: 0.8pt + ink, fill: luma(215))
    content((x(p1.at(k)) + 0.1, y + 0.6), anchor: "west", tiny[#p1.at(k)])
    let c = if k == 0 { warn } else { accent }
    rect((x(0), y), (x(p4.at(k)), y + 0.36), stroke: 0.8pt + c, fill: c.lighten(75%))
    content((x(p4.at(k)) + 0.1, y + 0.18), anchor: "west", tiny[#p4.at(k)])
    content((x(0) - 0.12, y + 0.4), anchor: "east", tiny(names.at(k)))
  }
  line((x(0), 1.3), (x(18), 1.3), stroke: 0.8pt + ink, mark: arrow(ink))
  for v in (0, 5, 10, 15) {
    line((x(v), 1.3), (x(v), 1.22), stroke: 0.7pt + ink)
    content((x(v), 1.18), anchor: "north", tiny[#v])
  }
  content((x(8), 0.98), anchor: "north", small[每个元素多少纳秒，上条一条线程、下条四条线程])
  content((0, 0.32), anchor: "north-west", box(width: 14cm, small[
    原子加不但比无同步的写法贵将近九倍，而且随线程数变慢：256 个计数器只占 16 个缓存行，
    每一次原子读改写都要把缓存行从别的核手里抢过来。私有副本用空间换掉了争用，
    分段归约则干脆取消了冲突——同一个目标的元素先排到一起连成一段，段内求和是一次普通的归约，
    代价是要先付一次排序的钱。]))
})
