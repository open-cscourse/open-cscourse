// 第 1 步：直接映射缓存。地址中的索引选出唯一的一行，把行里的标记和地址的标记比较。
#import "common.typ": *
#show: base
#canvas(length: 0.75cm, {
  import draw: *
  let w = 1.1pt + accent
  // 地址
  let seg(x0, x1, name) = {
    rect((x0, 12), (x1, 13), stroke: w, fill: accent.lighten(88%))
    content(((x0 + x1) / 2, 12.5), name)
  }
  seg(0, 5, [标记]); seg(5, 9, [索引]); seg(9, 14, [块内偏移])
  content((-0.3, 12.5), small[地址], anchor: "east")
  // 缓存的行
  let col(x0, x1, y0, y1, body, sel: false) = {
    rect((x0, y0), (x1, y1), stroke: 0.8pt + accent, fill: if sel { accent.lighten(70%) } else { white })
    content(((x0 + x1) / 2, (y0 + y1) / 2), body)
  }
  let rowy = ((10.1, [0]), (9.3, [1]), (8.5, [⋮]), (7.7, [169]))
  for (y, lab) in rowy {
    let sel = lab == [169]
    content((3.0, y + 0.4), small(lab), anchor: "east")
    if lab == [⋮] { content((6.0, y + 0.4), [⋮]) } else {
      col(3.2, 4.4, y, y + 0.8, small[V], sel: sel)
      col(4.4, 8.2, y, y + 0.8, small[标记], sel: sel)
      col(8.2, 13, y, y + 0.8, small[64 字节的数据块], sel: sel)
    }
  }
  content((3.0, 7.2), [⋮], anchor: "east")
  line((7, 12), (7, 10.95), stroke: w, mark: arrow(accent))
  content((7.15, 11.5), small[索引选出一行], anchor: "west")
  // 标记比较
  circle((6.3, 5.4), radius: 0.45, stroke: w, fill: white)
  content((6.3, 5.4), [＝])
  line((6.3, 7.7), (6.3, 5.85), stroke: w, mark: arrow(accent))
  line((2.5, 12), (2.5, 5.4), (5.85, 5.4), stroke: w, mark: arrow(accent))
  // 有效位与比较结果相与
  unit(draw, (8.6, 4.9), (10.4, 5.9), [与], new: true)
  line((6.75, 5.4), (8.6, 5.4), stroke: w, mark: arrow(accent))
  line((3.8, 7.7), (3.8, 4.3), (9.5, 4.3), (9.5, 4.9), stroke: w, mark: arrow(accent))
  line((10.4, 5.4), (11.0, 5.4), stroke: w)
  content((11.1, 5.4), text(fill: accent, weight: "bold")[命中], anchor: "west")
  // 块内偏移选出数据
  unit(draw, (10.4, 2.3), (13.6, 3.3), [选出所需的字节], new: true)
  line((12.7, 7.7), (12.7, 3.3), stroke: w, mark: arrow(accent))
  line((11.5, 12), (11.5, 11.4), (14.6, 11.4), (14.6, 2.8), (13.6, 2.8), stroke: w, mark: arrow(accent))
  line((12, 2.3), (12, 1.4), stroke: w, mark: arrow(accent))
  content((12, 1.1), text(fill: accent)[数据], anchor: "north")
})
