// 多体与流水化：缓存被分成按地址交叉的几个体，两次访问落在不同的体就可以同一个周期完成；命中过程分成几级流水。
#import "common.typ": *
#show: base
#canvas(length: 0.75cm, {
  import draw: *
  let w = 1.2pt + accent
  // 左：四个体
  content((0, 8.4), text(weight: "bold", fill: accent)[四个体按块号的低两位交叉], anchor: "west")
  unit(draw, (0, 4.2), (3.6, 6.2), [访存 A\ #small[块号 4k+1]], new: true)
  unit(draw, (0, 1.2), (3.6, 3.2), [访存 B\ #small[块号 4m+3]], new: true)
  for i in range(4) {
    unit(draw, (7.4, 7.2 - i * 2.0), (11.0, 8.4 - i * 2.0), [体 #i], new: i == 1 or i == 3)
  }
  line((3.6, 5.2), (7.4, 5.8), stroke: w, mark: arrow(accent))
  line((3.6, 2.2), (7.4, 1.8), stroke: w, mark: arrow(accent))
  content((5.5, 6.1), text(size: 6.5pt, fill: accent)[同一周期分别访问两个体], anchor: "south")
  content((5.5, 0.3), text(size: 6.5pt, fill: accent)[若两次访问落在同一体，则必须排队], anchor: "north")
  // 右：流水
  content((14.5, 8.4), text(weight: "bold", fill: accent)[命中过程分成三级流水], anchor: "west")
  let stage(x, name) = unit(draw, (x, 6.4), (x + 2.8, 7.8), name, new: true)
  stage(14.5, [读标记]); stage(17.9, [比较]); stage(21.3, [选数据])
  line((17.3, 7.1), (17.9, 7.1), stroke: w, mark: arrow(accent))
  line((20.7, 7.1), (21.3, 7.1), stroke: w, mark: arrow(accent))
  // 时空图
  for (i, name) in ([访存 1], [访存 2], [访存 3]).enumerate() {
    let y = 4.6 - i * 1.0
    content((14.2, y + 0.4), small(name), anchor: "east")
    for s in range(3) {
      let x = 14.5 + (i + s) * 1.8
      rect((x, y), (x + 1.7, y + 0.8), stroke: 0.7pt + accent, fill: accent.lighten(85%))
      content((x + 0.85, y + 0.4), small[#("读标记", "比较", "选数据").at(s)])
    }
  }
  line((14.5, 1.3), (22.5, 1.3), stroke: 0.8pt + ink, mark: arrow(ink))
  content((22.5, 1.2), small[时间], anchor: "north")
  content((18.5, 0.4), text(size: 6.5pt, fill: accent)[每个周期可以开始一次新的访问，命中延迟仍是三个周期], anchor: "north")
})
