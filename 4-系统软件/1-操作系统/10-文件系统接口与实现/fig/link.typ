// 第 3 步：硬链接与符号链接的差别。蓝色是符号链接这一侧，它多出一个自己的 inode，
// 内容是一串路径；红色标出符号链接会悬空而硬链接不会。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let ar = arrow(ink)
  let ab = arrow(accent)
  // 硬链接
  content((2.6, 4.2), small[硬链接])
  unit(draw, (0.0, 3.2), (2.2, 3.8), tiny[目录项 c → 4])
  unit(draw, (0.0, 2.3), (2.2, 2.9), tiny[目录项 d → 4])
  unit(draw, (3.4, 2.5), (5.4, 3.6), tiny[4 号 inode\ 链接数 2\ 块号、大小])
  line((2.2, 3.5), (3.4, 3.3), stroke: 0.9pt + ink, mark: ar)
  line((2.2, 2.6), (3.4, 2.8), stroke: 0.9pt + ink, mark: ar)
  content((0.0, 1.95), anchor: "north-west", tiny[
    两条目录项写的是同一个 inode 号，没有哪一条更正宗。\
    删掉其中一条只把链接数减到 1，数据分毫未动。])
  // 符号链接
  content((9.6, 4.2), small[符号链接])
  unit(draw, (6.4, 3.2), (8.4, 3.8), tiny[目录项 s → 7], new: true)
  unit(draw, (8.9, 2.9), (11.1, 4.0), tiny[7 号 inode\ 类型是符号链接\ 内容是“/d”], new: true)
  line((8.4, 3.5), (8.9, 3.45), stroke: 1pt + accent, mark: ab)
  line((10.0, 2.9), (10.0, 2.4), (5.0, 2.4), (5.0, 2.5), stroke: 1pt + accent, mark: ab)
  content((7.5, 2.35), anchor: "north", tiny(text(fill: accent)[再从根重走一遍 /d]))
  content((6.4, 1.95), anchor: "north-west", tiny[
    它自己就是一个文件，内容只是一串路径，#text(fill: warn)[目标被删掉就成了悬空链接]；\
    换来的是可以指向目录、也可以指向别的文件系统上的路径。])
})
