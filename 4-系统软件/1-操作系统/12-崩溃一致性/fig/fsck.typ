// 第 1 步：检查器核对的三条不变式，以及它唯一修不了的那一种。
// 蓝色是这一步新加的检查器，红色是它看得见却判断不了的情形。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  unit(draw, (0.0, 2.3), (2.2, 3.3), tiny[检查器\ 遍历整个镜像], new: true)
  let rows = (
    (3.5, [块位图说占用，没有 inode 引用它], [清掉这一位，空间收回来]),
    (2.8, [有 inode 引用它，块位图说空闲], [置上这一位，别的文件不再抢走]),
    (2.1, [链接数与真实的目录项数不符], [按数出来的目录项数改正]),
    (1.4, [块号落在数据区之外], [清掉这个指针，文件被截短]),
  )
  for (yy, lhs, rhs) in rows {
    content((2.6, yy), anchor: "west", tiny(lhs))
    line((7.3, yy), (8.0, yy), stroke: 0.8pt + accent, mark: arrow(accent))
    content((8.1, yy), anchor: "west", tiny(text(fill: accent, rhs)))
  }
  line((2.2, 2.9), (2.5, 2.9), stroke: 0.9pt + accent, mark: arrow(accent))
  content((2.6, 4.05), anchor: "west", small[能发现，也能修])
  // 修不了的那一种
  content((2.6, 0.1), anchor: "west", tiny(text(fill: warn)[同一个块被两个 inode 引用]))
  line((7.3, 0.1), (8.0, 0.1), stroke: 0.8pt + warn, mark: arrow(warn))
  content((8.1, 0.1), anchor: "west", tiny(text(fill: warn)[无从判断哪一边才是对的]))
  content((2.6, 0.72), anchor: "west", small(text(fill: warn)[能发现，修不了]))
  line((2.2, 2.5), (2.4, 2.5), (2.4, 0.1), (2.5, 0.1), stroke: 0.9pt + warn, mark: arrow(warn))
})
