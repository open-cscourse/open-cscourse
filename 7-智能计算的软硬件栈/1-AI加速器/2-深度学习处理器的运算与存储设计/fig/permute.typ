// 四个数的排列网络。每个方块是一个 2×2 开关，里面的记号表示它这一拍是直通还是交叉。
// 图中的开关状态把 (a, b, c, d) 排成 (a, c, b, d)。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let col = (1.6, 4.0, 6.4)
  let row = (2.2, 0.2)
  let sw(j, k, cross) = {
    let x = col.at(j)
    let y = row.at(k)
    unit(draw, (x, y), (x + 0.9, y + 1.2), text(size: 7pt, if cross { [交叉] } else { [直通] }),
      new: cross)
  }
  let inp(j, k, i) = (col.at(j), row.at(k) + 0.9 - i * 0.6)
  let outp(j, k, i) = (col.at(j) + 0.9, row.at(k) + 0.9 - i * 0.6)
  let wire(a, b) = line(a, b, stroke: 0.8pt + ink)
  // 三列开关：第一列与第三列按位置配对，中间一列把两条支路交叉过来
  sw(0, 0, false)
  sw(0, 1, true)
  sw(1, 0, false)
  sw(1, 1, true)
  sw(2, 0, false)
  sw(2, 1, true)
  for (k, i, name) in ((0, 0, [a]), (0, 1, [b]), (1, 0, [c]), (1, 1, [d])) {
    let q = inp(0, k, i)
    wire((q.at(0) - 1.0, q.at(1)), q)
    content((q.at(0) - 1.1, q.at(1)), anchor: "east", small(name))
  }
  for (k, i, name) in ((0, 0, [a]), (0, 1, [c]), (1, 0, [b]), (1, 1, [d])) {
    let q = outp(2, k, i)
    wire(q, (q.at(0) + 1.0, q.at(1)))
    content((q.at(0) + 1.1, q.at(1)), anchor: "west", small(name))
  }
  // 两级之间的连线：上面的开关把第 0 路送到同一行、第 1 路送到另一行
  for j in (0, 1) {
    for k in (0, 1) {
      for i in (0, 1) {
        wire(outp(j, k, i), inp(j + 1, i, k))
      }
    }
  }
  content((col.at(1) + 0.45, 3.7), anchor: "south", small[
    任意一种排列都可以这样一列一列地走通，n 个数要 2 log₂n − 1 列开关。])
  content((col.at(0) + 0.45, -0.5), anchor: "north", small[
    便笺按行对齐地读出，向量单元只会把两个向量按位置配对相乘，\
    要让 b 和 c 换个位置相遇，就得先过一遍排列网络。])
})
