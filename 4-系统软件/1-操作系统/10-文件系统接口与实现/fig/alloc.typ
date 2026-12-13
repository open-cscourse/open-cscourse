// 第 4 步：三种块分配方式在同一串交错追加下的样子。
// 蓝色是索引分配新加的索引块，红色是连续分配被迫整体搬家的那一次。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let ab = arrow(accent)
  let aw = arrow(warn)
  let w = 0.52
  let colour(c) = if c == "A" { rgb("#D0EBFF") } else if c == "B" { rgb("#E9E2F7") } else {
    rgb("#FFF0C8") }
  let strip(y, seq) = {
    for (i, c) in seq.enumerate() {
      if c == "." {
        cell(draw, i * w, y, w, 0.5, tiny[], bg: white)
      } else {
        cell(draw, i * w, y, w, 0.5, tiny(c), bg: colour(c))
      }
    }
  }
  // 连续分配
  content((-0.15, 4.65), anchor: "east", small[连续分配])
  strip(4.4, ("A", "A", "B", "B", "C", "C", ".", ".", ".", ".", ".", ".", "."))
  strip(3.5, (".", ".", "B", "B", "C", "C", ".", "A", "A", "A", ".", ".", "."))
  line((0.52, 4.4), (0.52, 4.05), (4.1, 4.05), (4.1, 3.98), stroke: 0.9pt + warn, mark: aw)
  content((6.95, 4.65), anchor: "west", tiny[紧邻的位置被 B 占着])
  content((6.95, 3.75), anchor: "west",
    tiny(text(fill: warn)[只能整体搬到后面]))
  // 链式分配
  content((-0.15, 2.65), anchor: "east", small[链式分配])
  strip(2.4, ("A", "B", "C", "A", "B", "C", "A", "B", "C", ".", ".", ".", "."))
  for (a, b) in ((0, 3), (3, 6)) {
    line((a * w + w / 2, 2.4), (a * w + w / 2, 2.15), (b * w + w / 2, 2.15),
      (b * w + w / 2, 2.4), stroke: 0.6pt + ink, mark: arrow(ink))
  }
  content((6.95, 2.65), anchor: "west", tiny[每块里留一个指向下一块的指针，\ 读第 k 块要先走过前 k−1 块])
  // 索引分配
  content((-0.15, 1.05), anchor: "east", small[索引分配])
  strip(0.8, ("A", "B", "C", "A", "B", "C", "A", "B", "C", ".", ".", ".", "."))
  unit(draw, (7.0, 0.65), (9.6, 1.35), tiny[A 的索引块\ 0, 3, 6], new: true)
  line((7.0, 1.0), (4.9, 1.0), stroke: 0.9pt + accent, mark: ab)
  content((9.75, 1.0), anchor: "west", tiny[一次读出全部块号])
  content((-1.55, 0.35), anchor: "north-west", tiny[
    实测同一串操作下，连续分配搬家 3697 次、白搬 36043 个块，还有 103 次扩展因为找不到\
    足够长的连续空闲而失败；链式和索引分到的块序列相同，读最后一块前者要 20 次、后者只要 2 次。])
})
