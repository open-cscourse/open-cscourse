// 第 4 步：改写一个数据块时，指针链上每一级都另写一份新的，最后一次超级块写完成换代。
// 蓝色是这一次新写的四个块，灰色是两代共享的旧块。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let node(x, yy, w, body, new) = {
    rect((x, yy), (x + w, yy + 0.6), radius: 0.08,
      stroke: 0.8pt + if new { accent } else { ink },
      fill: if new { accent.lighten(80%) } else { grey })
    content((x + w / 2, yy + 0.3), align(center, tiny(body)))
  }
  node(0.0, 3.4, 1.5, [超级块\ 根 = 旧], false)
  node(2.4, 3.4, 1.5, [旧根块], false)
  node(4.8, 3.4, 1.5, [旧 inode 块], false)
  node(7.2, 3.4, 1.5, [旧间接块], false)
  for i in range(4) { node(9.6 + i * 0.85, 3.4, 0.78, [旧], false) }
  node(2.4, 1.6, 1.5, [新根块], true)
  node(4.8, 1.6, 1.5, [新 inode 块], true)
  node(7.2, 1.6, 1.5, [新间接块], true)
  node(9.6, 1.6, 0.78, [新], true)
  for (a, b) in ((1.5, 2.4), (3.9, 4.8), (6.3, 7.2), (8.7, 9.6)) {
    line((a, 3.7), (b, 3.7), stroke: 0.8pt + ink, mark: arrow(ink))
  }
  for (a, b) in ((3.9, 4.8), (6.3, 7.2), (8.7, 9.6)) {
    line((a, 1.9), (b, 1.9), stroke: 0.8pt + accent, mark: arrow(accent))
  }
  line((0.75, 3.4), (0.75, 1.9), (2.4, 1.9), stroke: 1pt + warn, mark: arrow(warn))
  content((0.9, 2.6), anchor: "west", tiny(text(fill: warn)[一次超级块写\ 把根指针改过去]))
  for i in range(1, 4) {
    line((8.7, 1.75), (9.99 + i * 0.85, 3.4), stroke: (dash: "dotted", paint: ink,
      thickness: 0.5pt))
  }
  content((4.8, 0.95), anchor: "north", tiny[
    新间接块只有被改的那一项指向新数据块，其余各项仍指向两代共享的旧块。])
})
