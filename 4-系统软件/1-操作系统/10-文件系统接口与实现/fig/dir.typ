// 第 3 步：目录是一张从名字到 inode 号的表，路径解析就是沿着这张表一级一级地走。
// 蓝色是这一步新加入的目录内容块。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let ar = arrow(ink)
  let ab = arrow(accent)
  let node(x, y, body) = unit(draw, (x, y), (x + 1.5, y + 0.85), tiny(body))
  let dirblk(x, y, body) = unit(draw, (x, y), (x + 2.4, y + 0.85), tiny(body), new: true)
  node(0.0, 3.0, [1 号 inode\ 目录])
  dirblk(2.1, 3.0, [.→1  ..→1\ a→2])
  node(5.1, 3.0, [2 号 inode\ 目录 a])
  dirblk(7.2, 3.0, [.→2  ..→1\ b→3])
  node(0.0, 1.2, [3 号 inode\ 目录 b])
  dirblk(2.1, 1.2, [.→3  ..→2\ c→4])
  node(5.1, 1.2, [4 号 inode\ 文件 c])
  unit(draw, (7.2, 1.2), (9.6, 2.05), tiny[数据块\ hello])
  for (x, y) in ((1.5, 3.425), (4.5, 3.425), (6.6, 3.425), (1.5, 1.625), (4.5, 1.625),
                 (6.6, 1.625)) {
    line((x, y), (x + 0.6, y), stroke: 0.9pt + ink, mark: ar)
  }
  line((9.6, 3.0), (9.9, 3.0), (9.9, 2.6), (-0.3, 2.6), (-0.3, 1.625), (0.0, 1.625),
    stroke: 0.9pt + ink, mark: ar)
  content((0.0, 0.85), anchor: "north-west", tiny[
    每一级都要先读这一级目录的 inode，再读它的内容块，在块里逐项比较名字。\
    根目录的 inode 号写死在格式里（这里是 1 号），路径解析从它开始。\
    实测解析 /a/b/c 一共读了 12 个块，级数每多一级就多读两个块。])
})
