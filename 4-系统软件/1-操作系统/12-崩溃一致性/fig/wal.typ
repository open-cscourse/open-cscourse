// 第 2 步：一个事务的八次块写，提交点的位置决定恢复能不能正确判断。
// 上面一行是正确的次序，下面一行把提交记录提前，次序由 ../code/log.h 的 log_commit 实现。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let w = 1.05
  let draw_row(yy, items, tag) = {
    content((-0.15, yy + 0.3), anchor: "east", small(tag))
    for (i, it) in items.enumerate() {
      let (body, kind) = it
      let col = if kind == "c" { warn } else if kind == "l" { accent } else { ink }
      let bg = if kind == "c" { warn.lighten(80%) } else if kind == "l" { accent.lighten(85%) }
        else { grey }
      rect((i * w, yy), (i * w + w - 0.1, yy + 0.6), stroke: 0.7pt + col, fill: bg)
      content((i * w + (w - 0.1) / 2, yy + 0.3), align(center, tiny(body)))
    }
  }
  draw_row(2.0, (([日志\ 数据块], "l"), ([日志\ 位图块], "l"), ([日志\ inode 块], "l"),
    ([提交记录\ n = 3], "c"), ([装入\ 数据块], "i"), ([装入\ 位图块], "i"),
    ([装入\ inode 块], "i"), ([清日志头\ n = 0], "i")), [写前日志])
  draw_row(0.5, (([提交记录\ n = 3], "c"), ([日志\ 数据块], "l"), ([日志\ 位图块], "l"),
    ([日志\ inode 块], "l"), ([装入\ 数据块], "i"), ([装入\ 位图块], "i"),
    ([装入\ inode 块], "i"), ([清日志头\ n = 0], "i")), [提交记录提前])
  line((3 * w + 0.47, 2.75), (3 * w + 0.47, 2.65), stroke: 0.8pt + warn, mark: arrow(warn))
  content((3 * w + 0.47, 2.8), anchor: "south", tiny(text(fill: warn)[
    提交点：在它之前掉电整个事务作废，在它之后掉电恢复把事务补完]))
  line((2 * w + 0.47, 0.4), (2 * w + 0.47, 0.3), stroke: 0.8pt + warn, mark: arrow(warn))
  content((2 * w + 0.47, 0.2), anchor: "north", tiny(text(fill: warn)[
    在这里掉电，恢复看见提交记录就把半截的日志当成完整事务装了进去]))
})
