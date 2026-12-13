// 第 0 步：只往前推的分配器。蓝色是这一步做出来的东西，一个指针和把它往前挪的动作；
// 红色是这个做法的代价，释放掉的块留在原地，再也没有人用得上。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let y = 1.0
  let h = 0.72
  // 向内核要来的那段匿名映射
  rect((0, y - 0.3), (13, y + h + 0.3), radius: 0.12, stroke: 0.9pt + ink, fill: white)
  content((0.1, y + h + 0.5), anchor: "west", tiny[用 `mmap` 一次要来的匿名映射])
  // 已经切出去的块：有的还活着，有的已经死了
  let cells = ((0.2, 1.1, true), (1.3, 0.8, false), (2.1, 1.5, false), (3.6, 0.9, true),
               (4.5, 1.2, false), (5.7, 0.7, true), (6.4, 1.6, false), (8.0, 1.0, false))
  for (x, w, alive) in cells {
    rect((x, y), (x + w, y + h), stroke: 0.8pt + (if alive { ink } else { warn }),
      fill: if alive { grey } else { warn.lighten(88%) })
    content((x + w / 2, y + h / 2), tiny(if alive [活] else [死]))
  }
  // 分配只做一件事：把这个指针往前挪
  line((9.0, y + h + 0.95), (9.0, y + h + 0.1), stroke: 1pt + accent, mark: arrow(accent))
  content((9.0, y + h + 1.0), anchor: "south", small(text(fill: accent)[`top`]))
  line((9.3, y + h + 0.6), (10.6, y + h + 0.6), stroke: 1pt + accent, mark: arrow(accent))
  content((10.7, y + h + 0.6), anchor: "west", tiny(text(fill: accent)[每次分配只把它往前推]))
  content((11.0, y + h / 2), anchor: "center", tiny[还没动过])
  // 下方：推进过的距离与真正需要的空间
  line((0.2, y - 0.55), (9.0, y - 0.55), stroke: 0.8pt + warn, mark: biarrow(warn))
  content((4.6, y - 0.72), anchor: "north", tiny(text(fill: warn)[十万次分配一共推进 37.6 MiB]))
  line((0.2, y - 1.15), (3.0, y - 1.15), stroke: 0.8pt + ink, mark: biarrow(ink))
  content((1.6, y - 1.32), anchor: "north", tiny[同时活着的最多只有 3.45 MiB])
})
