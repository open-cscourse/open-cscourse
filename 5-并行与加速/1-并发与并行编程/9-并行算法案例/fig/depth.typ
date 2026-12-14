// 第 1 步：桶数这个旋钮同时拨动两样东西。深度（蓝）随桶数成比例下降，
// 而两条线程上的总时间（灰）因为计数与散布两遍而上升。数字由 ../code/s1.c 测得。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bs = ([2], [8], [32], [128])
  let dep = (232.3, 53.2, 12.9, 3.2)
  let tot = (271.1, 296.0, 344.8, 391.4)
  let y(v) = 0.9 + 3.0 * v / 400.0
  let x(i) = 2.3 + 2.55 * i
  line((1.4, y(0)), (x(3) + 1.0, y(0)), stroke: 0.8pt + ink)
  line((1.4, y(0)), (1.4, y(420)), stroke: 0.8pt + ink, mark: arrow(ink))
  for v in (0, 100, 200, 300, 400) {
    line((1.28, y(v)), (1.4, y(v)), stroke: 0.6pt + ink)
    content((1.2, y(v)), anchor: "east", tiny[#v])
  }
  content((1.0, y(420)), anchor: "south-west", small[毫秒])
  for i in range(4) {
    rect((x(i) - 0.88, y(0)), (x(i) - 0.06, y(dep.at(i))), stroke: 0.6pt + accent,
      fill: accent.lighten(80%))
    rect((x(i) + 0.06, y(0)), (x(i) + 0.88, y(tot.at(i))), stroke: 0.6pt + ink, fill: grey)
    content((x(i) - 0.47, y(dep.at(i))), anchor: "south", tiny(text(fill: accent)[#dep.at(i)]))
    content((x(i) + 0.47, y(tot.at(i))), anchor: "south", tiny[#tot.at(i)])
    content((x(i), y(0) - 0.12), anchor: "north", tiny(bs.at(i)))
  }
  line((1.4, y(44.5)), (x(3) + 1.0, y(44.5)), stroke: (dash: "dashed", paint: warn,
    thickness: 1pt))
  content((x(3) + 1.0, y(90)), anchor: "south-east", tiny(text(fill: warn)[
    归并排序的深度 44.5 毫秒，与一切旋钮无关]))
  content((x(1.5), y(0) - 0.45), anchor: "north", small[桶数])
  content((1.4, y(0) - 1.0), anchor: "north-west", box(width: 13.5cm, small[
    蓝色是深度，即最大的那个桶排完所需的时间；灰色是两条线程上的实测总时间。
    桶数加到 128 时深度只剩 3.2 毫秒，比归并排序的归并链短十四倍，
    代价是计数与散布两遍各要多走一次，总时间涨了 44%。]))
})
