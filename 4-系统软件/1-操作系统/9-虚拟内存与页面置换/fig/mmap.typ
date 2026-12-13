// 第 2 步：算一个 64 MiB 文件的字节和，两条路各要多少次系统调用、多少次拷贝。
// 数字由 ../code/v2.c 在本机测得。蓝色是映射这一条新接上的通路。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let row(y, c, mark_copy) = {
    unit(draw, (0.2, y), (2.2, y + 0.75), small[磁盘上的文件], col: c,
      bg: if c == accent { accent.lighten(88%) } else { grey })
    unit(draw, (3.0, y), (5.2, y + 0.75), small[内核的页缓存], col: c,
      bg: if c == accent { accent.lighten(88%) } else { grey })
    line((2.2, y + 0.375), (3.0, y + 0.375), stroke: 0.9pt + c, mark: arrow(c))
    content((2.6, y + 0.85), anchor: "south", tiny[缺页时读入])
  }
  // 上面一条：读写系统调用把字节搬进自己的缓冲区
  content((0.2, 3.5), anchor: "west", small[用读写系统调用])
  row(2.6, ink, true)
  unit(draw, (6.0, 2.6), (8.4, 3.35), small[进程的缓冲区])
  unit(draw, (9.2, 2.6), (11.0, 3.35), small[求和的循环])
  line((5.2, 2.975), (6.0, 2.975), stroke: 1.2pt + warn, mark: arrow(warn))
  content((5.6, 3.45), anchor: "south", tiny(text(fill: warn)[拷贝]))
  line((8.4, 2.975), (9.2, 2.975), stroke: 0.9pt + ink, mark: arrow(ink))
  content((11.4, 2.975), anchor: "west", small[16385 次系统调用\ 每字节拷贝一次\ 73 毫秒])

  // 下面一条：把页缓存里的那一份直接摆进地址空间
  content((0.2, 1.75), anchor: "west", small(text(fill: accent)[用内存映射]))
  row(0.5, accent, false)
  unit(draw, (9.2, 0.5), (11.0, 1.25), small[求和的循环], new: true)
  line((5.2, 0.875), (9.2, 0.875), stroke: 1.2pt + accent, mark: arrow(accent))
  content((7.2, 1.35), anchor: "south", tiny(text(fill: accent)[页表项直接指过去，不再拷贝]))
  content((11.4, 0.875), anchor: "west", small[2 次系统调用\ 零次拷贝\ 36 毫秒])
})
