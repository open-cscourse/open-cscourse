// 第 2 步：显式空闲链表。蓝色是这一步加进来的两个指针，它们存在空闲块那块反正没人用的
// 载荷里，于是查找只走空闲块。链表里的前后与内存里的前后是两回事。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 上半：空闲块内部多出来的两个指针
  let y = 2.5
  let h = 0.72
  unit(draw, (0, y), (0.85, y + h), tiny[头部])
  unit(draw, (0.85, y), (2.1, y + h), tiny[`next`], new: true)
  unit(draw, (2.1, y), (3.35, y + h), tiny[`prev`], new: true)
  unit(draw, (3.35, y), (4.6, y + h), tiny[未用], bg: white, col: ink)
  unit(draw, (4.6, y), (5.45, y + h), tiny[脚部])
  content((2.72, y + h + 0.12), anchor: "south",
    tiny(text(fill: accent)[空闲块的载荷区没有人用，正好拿来存链表指针]))
  content((5.6, y + h / 2), anchor: "west",
    tiny[这四个字要放得下，最小块因此是 32 字节；\ 已分配块的格式一字未改])
  // 下半：内存里的顺序与链表里的顺序
  let y2 = 0.5
  let h2 = 0.66
  let cells = ((0.9, 1.4, true), (2.3, 1.6, false), (3.9, 1.1, true),
               (5.0, 1.3, false), (6.3, 1.9, true), (8.2, 1.5, false), (9.7, 1.2, true))
  for (x, w, alloc) in cells {
    blk(draw, x, y2, w, h2, tiny(if alloc [已分配] else [空闲]), alloc: alloc)
  }
  // 表头指针与链表上的连线：后进先出插入，链表顺序与地址顺序无关
  content((0.85, y2 - 0.1), anchor: "east", tiny(text(fill: accent)[表头]))
  let order = ((0.95, 8.95), (8.95, 3.1), (3.1, 5.65))
  for (a, b) in order {
    bezier((a, y2 - 0.06), (b, y2 - 0.06), ((a + b) / 2, y2 - 0.75),
      stroke: 0.9pt + accent, mark: arrow(accent))
  }
  content((5.4, y2 - 1.0), anchor: "north",
    tiny(text(fill: accent)[链表里的前后是逻辑上的相邻，与地址顺序无关；合并要找的是物理上的邻居，仍然靠头部和脚部]))
})
