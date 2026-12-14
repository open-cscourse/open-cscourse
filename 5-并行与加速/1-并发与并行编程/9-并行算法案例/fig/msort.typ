// 第 0 步：归并排序的依赖结构。左边是派生汇合的递归树，右边是关键路径上那条归并链，
// 各级的长度逐级减半，加起来相当于搬运 2n 个元素。数字由 ../code/s0.c 测得。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let node(x, y, lab, new: false) = {
    circle((x, y), radius: 0.42, stroke: 0.9pt + (if new { accent } else { ink }),
      fill: if new { accent.lighten(85%) } else { grey })
    content((x, y), tiny(lab))
  }
  // 左：递归树，右半派生出去，左半自己做，回到父节点时做一次串行归并
  node(2.4, 3.6, [n])
  node(1.2, 2.4, [n/2])
  node(3.6, 2.4, [n/2], new: true)
  node(0.6, 1.2, [n/4])
  node(1.8, 1.2, [n/4], new: true)
  for (a, b) in (((2.4, 3.6), (1.2, 2.4)), ((2.4, 3.6), (3.6, 2.4)),
                 ((1.2, 2.4), (0.6, 1.2)), ((1.2, 2.4), (1.8, 1.2))) {
    line(a, b, stroke: 0.7pt + ink)
  }
  content((4.0, 2.4), anchor: "west", tiny(text(fill: accent)[派生出去的右半]))
  for (x, y, len) in ((2.4, 3.6, 0.95), (1.2, 2.4, 0.6), (0.6, 1.2, 0.4)) {
    line((x - 0.4, y), (x - 0.4 - len, y), stroke: 1.2pt + warn,
      mark: (start: ">", fill: warn, scale: 0.5))
  }
  content((0.1, 3.6), anchor: "east", tiny(text(fill: warn)[归并 n]))
  content((2.4, 4.15), anchor: "south", small[递归树与关键路径上的归并])
  // 右：归并链各级的长度
  let bx = 7.2
  let ms = (22.3, 11.1, 5.6, 2.8, 1.4, 0.7)
  for (j, v) in ms.enumerate() {
    let w = 5.0 * v / 22.3
    rect((bx, 3.5 - j * 0.42), (bx + w, 3.5 - j * 0.42 + 0.3), radius: 0.04,
      stroke: 0.5pt + warn, fill: warn.lighten(85%))
    content((bx - 0.12, 3.65 - j * 0.42), anchor: "east",
      tiny(if j == 0 { [n] } else { [n/#calc.pow(2, j)] }))
  }
  content((bx + 5.1, 3.65), anchor: "west", tiny[22.3 毫秒])
  content((bx + 2.6, 4.15), anchor: "south", small[关键路径上各级归并的长度])
  content((bx, 1.1), anchor: "north-west", box(width: 6.2cm, tiny[
    各级逐级减半，总长相当于搬运 $2n$ 个元素：实测 44.5 毫秒，
    而串行全程 455 毫秒，于是 $W slash D = 10.2$。]))
  content((0, 0.35), anchor: "north-west", box(width: 14cm, small[
    左半与右半互不依赖，所以可以派生出去；而每回到一个父节点就要做一次串行归并，
    这些归并首尾相接构成关键路径。路径的长度与线程数无关，只与 $n$ 有关。]))
})
