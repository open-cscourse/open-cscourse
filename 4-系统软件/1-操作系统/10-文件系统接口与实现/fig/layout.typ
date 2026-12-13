// 第 1 步：镜像文件被切成几段，各段的块数由 ../code/f1.c 算出并实测。
// 蓝色是这一步新铺出来的元数据各段，灰色是留给文件内容的数据区。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let y = 2.0
  let h = 0.9
  let segs = (
    (0.0, 0.9, [超级块\ 1 块], true),
    (0.9, 0.9, [inode\ 位图\ 1 块], true),
    (1.8, 0.9, [块位图\ 1 块], true),
    (2.7, 2.4, [inode 表\ 8 块，128 个 inode], true),
    (5.1, 6.4, [数据区 4085 块], false),
  )
  for (x, w, body, isnew) in segs {
    rect((x, y), (x + w, y + h), stroke: 0.9pt + if isnew { accent } else { ink },
      fill: if isnew { accent.lighten(88%) } else { grey })
    content((x + w / 2, y + h / 2), align(center, tiny(body)))
  }
  // 块号刻度
  for (x, label) in ((0.0, [0]), (0.9, [1]), (1.8, [2]), (2.7, [3]), (5.1, [11]), (11.5, [4096])) {
    line((x, y), (x, y - 0.2), stroke: 0.5pt + ink)
    content((x, y - 0.25), anchor: "north", tiny(label))
  }
  content((5.75, y - 0.75), anchor: "north", tiny[块号])
  // inode 表内部
  line((2.7, y + h), (2.7, y + h + 0.5), (4.3, y + h + 0.5), stroke: 0.5pt + accent)
  line((5.1, y + h), (5.1, y + h + 0.5), (7.0, y + h + 0.5), stroke: 0.5pt + accent)
  for i in range(16) {
    cell(draw, 4.3 + i * 0.17, y + h + 0.35, 0.17, 0.3, tiny[], col: accent,
      bg: accent.lighten(80%))
  }
  content((7.15, y + h + 0.5), anchor: "west", tiny[一块装 16 个 32 字节的 inode])
  content((0.0, y - 0.95), anchor: "north-west", tiny[
    2 MiB 的镜像、512 字节一块，元数据只占 11 块，也就是全盘的 0.27%。\
    超级块固定在 0 号块，挂载就是读出它、认出魔数，此后才知道其余各段在哪里。])
})
