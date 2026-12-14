// 第 2 步：自旋锁的吞吐随线程数不升反降，每次加解锁的周期数同步变大。
// 数据由 ../code/m2.c 测得，每项取三轮中最好的一轮。
#import "common.typ": *
#show: base
#let rows = ((1, 85.48, 25.7), (2, 28.44, 77.3), (3, 12.17, 180.8), (4, 12.96, 169.7))
#canvas(length: 1cm, {
  import draw: *
  content((0, 4.3), anchor: "north-west", small[每秒加解锁次数（百万）])
  line((-0.1, 0), (4.6, 0), stroke: 0.8pt + ink)
  for (i, r) in rows.enumerate() {
    let h = r.at(1) / 85.48 * 3.3
    rect((i * 1.1, 0), (i * 1.1 + 0.75, h), fill: accent.lighten(70%), stroke: 0.8pt + accent)
    content((i * 1.1 + 0.375, h + 0.08), anchor: "south", tiny[#r.at(1)])
    content((i * 1.1 + 0.375, -0.12), anchor: "north", tiny[#r.at(0) 条])
  }
  let x1 = 6.2
  content((x1, 4.3), anchor: "north-west", small[一次加解锁花掉的周期数])
  line((x1 - 0.1, 0), (x1 + 4.6, 0), stroke: 0.8pt + ink)
  for (i, r) in rows.enumerate() {
    let h = r.at(2) / 180.8 * 3.3
    rect((x1 + i * 1.1, 0), (x1 + i * 1.1 + 0.75, h), fill: warn.lighten(75%), stroke: 0.8pt + warn)
    content((x1 + i * 1.1 + 0.375, h + 0.08), anchor: "south", tiny[#r.at(2)])
    content((x1 + i * 1.1 + 0.375, -0.12), anchor: "north", tiny[#r.at(0) 条])
  }
  content((0, -0.7), anchor: "north-west", note(11.0)[
    锁是对的，计数一次不多一次不少，可线程加到四倍吞吐只剩七分之一：
    这条缓存行每被抢一次就要在核之间走一趟，连解锁的人都得先把它抢回来。])
})
