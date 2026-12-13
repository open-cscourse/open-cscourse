// 第 1 步：块的格式与隐式空闲链表。蓝色是这一步加进来的头部与脚部，
// 它们让 free 只凭一个指针就知道块有多大，也让任何一个块都能往回找到前一个块。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 上半：一个块的内部结构
  let y = 2.6
  let h = 0.8
  unit(draw, (0, y), (1.3, y + h), tiny[头部], new: true)
  unit(draw, (1.3, y), (4.6, y + h), tiny[有效载荷], bg: white, col: ink)
  unit(draw, (4.6, y), (5.4, y + h), tiny[填充], bg: grey, col: ink)
  unit(draw, (5.4, y), (6.7, y + h), tiny[脚部], new: true)
  content((0.65, y - 0.12), anchor: "north", tiny[8 字节])
  content((2.95, y - 0.12), anchor: "north", tiny[`malloc` 返回这里])
  content((5.0, y + h + 0.1), anchor: "south", tiny[补到 16 的倍数])
  content((6.05, y - 0.12), anchor: "north", tiny[8 字节])
  // 头部那个字里存了什么
  let x0 = 7.6
  unit(draw, (x0, y), (x0 + 3.4, y + h), tiny[块大小，一定是 16 的倍数], new: true)
  for i in range(3) {
    unit(draw, (x0 + 3.4 + i * 0.42, y), (x0 + 3.82 + i * 0.42, y + h), tiny[空], new: true)
  }
  unit(draw, (x0 + 4.66, y), (x0 + 5.08, y + h), tiny[`a`], new: true,
    bg: accent.lighten(60%))
  content((x0 + 1.7, y + h + 0.1), anchor: "south", tiny[第 63 位到第 4 位])
  content((x0 + 4.87, y + h + 0.1), anchor: "south", tiny[第 0 位])
  content((x0 + 2.54, y - 0.12), anchor: "north", tiny[低 4 位反正是零，拿一位记这个块在不在用])
  // 下半：按头部里的大小一路往后跳
  let y2 = 0.5
  let h2 = 0.72
  unit(draw, (0, y2), (0.55, y2 + h2), tiny[序], bg: accent.lighten(60%), col: accent)
  let cells = ((0.55, 1.5, true), (2.05, 2.4, false), (4.45, 1.2, true),
               (5.65, 3.1, false), (8.75, 1.8, true))
  for (x, w, alloc) in cells {
    blk(draw, x, y2, w, h2, if alloc [已分配] else [空闲], alloc: alloc, new: false)
  }
  unit(draw, (10.55, y2), (11.1, y2 + h2), tiny[尾], bg: accent.lighten(60%), col: accent)
  for (x, w, _) in cells {
    bezier((x + 0.1, y2 + h2 + 0.08), (x + w + 0.1, y2 + h2 + 0.08),
      (x + w / 2, y2 + h2 + 0.55), stroke: 0.7pt + accent, mark: arrow(accent))
  }
  content((5.55, y2 - 0.15), anchor: "north",
    tiny[从一个头部加上它记的大小，就到了下一个块的头部；空闲块之间没有任何指针，\ 要找下一个空闲块，只能把路过的已分配块也走一遍])
})
