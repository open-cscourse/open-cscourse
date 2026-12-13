// 第 3 步：贝拉迪异常。同一条引用串上，先进先出从三个页框加到四个，缺页反而多了一次。
// 两张表与计数由 ../code/v3.c 的 belady 串逐步产生。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let s = (1, 2, 3, 4, 1, 2, 5, 1, 2, 3, 4, 5)
  let cw = 0.62
  let ch = 0.46
  let x0 = 2.1
  let panel(y0, rows, faults, title, head) = {
    let n = rows.len()
    content((x0 - 0.15, y0 + n * ch / 2), anchor: "east", small(title))
    if head {
      content((x0 - 0.15, y0 + (n + 0.5) * ch), anchor: "east", tiny[访问的页])
    }
    for (t, p) in s.enumerate() {                       // 最上面一行是这一次访问的页
      rect((x0 + t * cw, y0 + n * ch), (x0 + (t + 1) * cw, y0 + (n + 1) * ch),
        fill: if faults.at(t) == 1 { warn.lighten(82%) } else { good.lighten(85%) },
        stroke: 0.4pt + ink)
      content((x0 + (t + 0.5) * cw, y0 + (n + 0.5) * ch), tiny[#p])
    }
    for (r, row) in rows.enumerate() {
      let yy = y0 + (n - 1 - r) * ch
      for (t, v) in row.enumerate() {
        rect((x0 + t * cw, yy), (x0 + (t + 1) * cw, yy + ch), fill: white, stroke: 0.4pt + ink)
        content((x0 + (t + 0.5) * cw, yy + ch / 2), tiny(if v == 0 [] else [#v]))
      }
    }
    content((x0 + 12 * cw + 0.2, y0 + n * ch / 2), anchor: "west",
      small[缺页 #faults.sum() 次])
  }
  // 三个页框：第 8、9、12 次访问命中，一共缺九次
  panel(3.1, (
    (1, 1, 1, 4, 4, 4, 5, 5, 5, 5, 5, 5),
    (0, 2, 2, 2, 1, 1, 1, 1, 1, 3, 3, 3),
    (0, 0, 3, 3, 3, 2, 2, 2, 2, 2, 4, 4),
  ), (1, 1, 1, 1, 1, 1, 1, 0, 0, 1, 1, 0), [三个页框], true)
  // 四个页框：只有第 5、6 次命中，一共缺十次
  panel(0.3, (
    (1, 1, 1, 1, 1, 1, 5, 5, 5, 5, 4, 4),
    (0, 2, 2, 2, 2, 2, 2, 1, 1, 1, 1, 5),
    (0, 0, 3, 3, 3, 3, 3, 3, 2, 2, 2, 2),
    (0, 0, 0, 4, 4, 4, 4, 4, 4, 3, 3, 3),
  ), (1, 1, 1, 1, 0, 0, 1, 1, 1, 1, 1, 1), [四个页框], true)
})
