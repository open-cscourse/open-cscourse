// 关键字优先与提前重启：缓存块由 8 个字依次从下一级到达，处理器需要的是其中的第 5 个字。
#import "common.typ": *
#show: base
#canvas(length: 0.75cm, {
  import draw: *
  let X(t) = t * 1.2
  let words(y, order, mark, new: false) = {
    for (i, wd) in order.enumerate() {
      let hit = wd == 5
      rect((X(i), y), (X(i + 1), y + 0.9), stroke: 0.8pt + if hit { accent } else { ink },
        fill: if hit { accent.lighten(70%) } else { grey })
      content((X(i + 0.5), y + 0.45), small[字 #wd])
    }
  }
  let row(y, title, order, wait, new) = {
    content((-0.3, y + 0.45), small(title), anchor: "east")
    words(y, order, none)
    // 处理器拿到第 5 个字的时刻
    let k = order.position(w => w == wait)
    line((X(k + 1), y - 0.2), (X(k + 1), y + 1.3), stroke: (paint: accent, thickness: 1.2pt), mark: (end: ">", fill: accent, scale: 0.5))
    content((X(k + 1) + 0.1, y + 1.55), text(size: 6.5pt, fill: accent)[处理器继续执行], anchor: "west")
  }
  let seq = (1, 2, 3, 4, 5, 6, 7, 8)
  row(6.0, [整块到齐后再重启], seq, 8, false)
  row(3.0, [提前重启：字 5 一到就继续], seq, 5, true)
  row(0.0, [关键字优先：从字 5 开始传，回绕到字 4], (5, 6, 7, 8, 1, 2, 3, 4), 5, true)
  line((0, -0.9), (X(8), -0.9), stroke: 0.8pt + ink, mark: arrow(ink))
  content((X(8), -1.0), small[时间（每个字一个节拍）], anchor: "north")
})
