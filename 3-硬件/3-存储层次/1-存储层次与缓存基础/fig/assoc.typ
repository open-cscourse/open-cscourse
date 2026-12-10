// 第 2 步：组相联缓存。索引选出一组，组里的 4 路同时和地址的标记比较。
#import "common.typ": *
#show: base
#canvas(length: 0.75cm, {
  import draw: *
  let w = 1.1pt + accent
  let seg(x0, x1, name, new: false) = {
    rect((x0, 12), (x1, 13), stroke: 1.1pt + if new { accent } else { ink }, fill: if new { accent.lighten(88%) } else { grey })
    content(((x0 + x1) / 2, 12.5), name)
  }
  seg(0, 5, [标记]); seg(5, 9, [索引]); seg(9, 14, [块内偏移])
  content((-0.3, 12.5), small[地址], anchor: "east")
  // 4 路 × 若干组。第 0 路是上一步已有的部分，第 1 到 3 路是这一步新加的。
  for k in range(4) {
    content((3.2 + k * 3.1 + 1.4, 11.3), small[第 #k 路], anchor: "south")
  }
  let rows = ((10.1, [0]), (9.3, [1]), (8.5, [⋮]), (7.7, [169]))
  for (y, lab) in rows {
    let sel = lab == [169]
    content((3.0, y + 0.4), small(lab), anchor: "east")
    for k in range(4) {
      let x0 = 3.2 + k * 3.1
      let new = k > 0
      let c = if new { accent } else { ink }
      if lab == [⋮] { content((x0 + 1.4, y + 0.4), [⋮]) } else {
        rect((x0, y), (x0 + 2.8, y + 0.8), stroke: 0.8pt + c,
          fill: if sel { c.lighten(70%) } else if new { white } else { grey })
        content((x0 + 1.4, y + 0.4), small[V 标记 数据块])
      }
    }
  }
  content((3.0, 7.2), [⋮], anchor: "east")
  line((7, 12), (7, 11.75), (16.3, 11.75), (16.3, 8.1), (15.5, 8.1), stroke: w, mark: arrow(accent))
  content((16.45, 10.0), small[索引选出一组], anchor: "west")
  // 4 个比较器
  for k in range(4) { line((4.6 + k * 3.1, 7.7), (4.6 + k * 3.1, 6.1), stroke: w, mark: arrow(accent)) }
  unit(draw, (3.2, 4.9), (15.4, 6.1), [4 个比较器同时比较，每一路的标记各与地址的标记比较一次，并检查有效位], new: true)
  line((2.5, 12), (2.5, 5.5), (3.2, 5.5), stroke: w, mark: arrow(accent))
  line((9.3, 4.9), (9.3, 4.0), stroke: w, mark: arrow(accent))
  content((9.3, 3.7), text(fill: accent)[任何一路相等且有效就命中，由这一路提供数据], anchor: "north")
})
