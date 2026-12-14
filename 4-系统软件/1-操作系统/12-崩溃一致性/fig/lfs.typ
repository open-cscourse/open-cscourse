// 第 5 步：所有写都追加到当前段的末尾，inode 映射表记住每个文件的 inode 现在在哪一块，
// 清理挑最空的一段把活块搬走。蓝色是这一步新加的 inode 映射表与追加指针。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let y = 1.6
  let sw = 1.6
  let names = ([段 0\ 已满], [段 1\ 已满], [段 2\ 已满], [段 3\ 正在写], [段 4\ 空闲])
  for (i, nm) in names.enumerate() {
    rect((i * sw, y), (i * sw + sw - 0.08, y + 0.75), stroke: 0.8pt + ink,
      fill: if i == 3 { accent.lighten(88%) } else { grey })
    content((i * sw + (sw - 0.08) / 2, y + 0.375), align(center, tiny(nm)))
  }
  // 段内的块
  for k in range(8) {
    let dead = k < 5
    rect((3 * sw + 0.04 + k * 0.18, y - 0.5), (3 * sw + 0.19 + k * 0.18, y - 0.1),
      stroke: 0.4pt + accent, fill: if dead { accent.lighten(55%) } else { white })
  }
  content((3 * sw + 1.6, y - 0.3), anchor: "west", tiny[追加指针一路往右走，段内始终是顺序写])
  line((3 * sw + 1.0, y - 0.3), (3 * sw + 1.5, y - 0.3), stroke: 0.9pt + accent,
    mark: arrow(accent))
  // inode 映射表
  unit(draw, (0.0, 3.0), (4.3, 3.85), tiny[inode 映射表\ 每个文件的 inode 现在在哪一块],
    new: true)
  line((2.15, 3.0), (2.15, y + 0.78), stroke: 0.9pt + accent, mark: arrow(accent))
  content((4.5, 3.42), anchor: "west", tiny[
    改写一个块只要追加数据块和 inode 块两次写，\ 上面各级指针不必跟着改])
  // 清理
  line((0.8, y), (0.8, y - 0.9), (3 * sw + 0.5, y - 0.9), (3 * sw + 0.5, y - 0.55),
    stroke: 0.9pt + warn, mark: arrow(warn))
  content((1.0, y - 1.05), anchor: "west", tiny(text(fill: warn)[
    清理：挑最空的一段，把它里面还活着的块搬到追加指针后面，整段回收]))
})
