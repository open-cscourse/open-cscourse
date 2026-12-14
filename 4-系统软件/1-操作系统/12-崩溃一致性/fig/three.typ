// 第 0 步：给文件追加一个块要改的三处，块号由 ../code/c0.c 实测。
// 蓝色是这一次操作要改的三处，红色标出三处只写出一部分之后最坏的那两种后果。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let y = 3.0
  let h = 0.85
  let segs = ((0.0, 0.8, [超级块\ 0]), (0.8, 0.8, [inode\ 位图 1]), (1.6, 0.9, [块位图\ 2]),
    (2.5, 1.9, [inode 表\ 3–10]), (4.4, 2.0, [日志区\ 11–42]), (6.4, 5.6, [数据区 43–4095]))
  for (x, w, body) in segs {
    rect((x, y), (x + w, y + h), stroke: 0.8pt + ink, fill: grey)
    content((x + w / 2, y + h / 2), align(center, tiny(body)))
  }
  content((6.0, y + h + 0.12), anchor: "south", small[一次“给文件追加一个块”要改这三处])
  // 三个着色的位置，以及引到下面的标注
  let spots = ((2.05, 1.2, [块位图里的第 46 位]), (3.2, 4.6, [inode 2 的长度与指针]),
    (8.6, 8.6, [46 号数据块的内容]))
  for (x, lx, body) in spots {
    rect((x - 0.12, y - 0.16), (x + 0.12, y), stroke: 0.8pt + accent, fill: accent.lighten(50%))
    line((x, y - 0.18), (x, y - 0.5), (lx, y - 0.5), (lx, y - 0.72),
      stroke: 0.9pt + accent, mark: arrow(accent))
    content((lx, y - 0.78), anchor: "north", tiny(text(fill: accent, body)))
  }
  content((1.2, y - 1.35), anchor: "north", align(center, tiny(text(fill: warn)[
    只写它不写 inode\ 这个块被白白漏掉])))
  content((4.6, y - 1.35), anchor: "north", align(center, tiny(text(fill: warn)[
    只写它不写位图\ 别的文件会把它分走])))
  for lx in (1.2, 4.6) {
    line((lx, y - 1.05), (lx, y - 1.3), stroke: 0.7pt + warn, mark: arrow(warn))
  }
})
