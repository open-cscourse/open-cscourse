// 两种执行模型：由程序计数器驱动的顺序模型，与由操作数就绪驱动的数据流模型。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左边：顺序执行
  content((0, 5.3), anchor: "west", small[冯·诺依曼模型，PC 指到哪里就执行哪一条])
  let prog = ("t1 = a * b", "t2 = c + d", "t3 = t1 - t2", "t4 = t1 + t2", "r  = t3 * t4")
  for (i, l) in prog.enumerate() {
    unit(draw, (0.9, 4.5 - i * 0.75), (4.2, 5.1 - i * 0.75), mono(l))
    if i < 4 {
      line((2.55, 4.5 - i * 0.75), (2.55, 4.35 - i * 0.75), stroke: 0.8pt + ink, mark: arrow(ink))
    }
    content((0.75, 4.8 - i * 0.75), anchor: "east", mono(str(i * 4)))
  }
  content((0.0, 0.95), anchor: "west", small[
    先后次序由 PC 规定，\ 哪怕前两条互不相干也得一条一条来])

  // 右边：数据流
  content((5.8, 5.3), anchor: "west", small[数据流模型，输入到齐的节点就可以执行])
  let node(x, y, body, new) = unit(draw, (x, y), (x + 1.3, y + 0.6), mono(body), new: new)
  node(6.2, 4.4, "a * b", true)
  node(8.6, 4.4, "c + d", true)
  node(6.2, 3.1, "t1 - t2", false)
  node(8.6, 3.1, "t1 + t2", false)
  node(7.4, 1.8, "t3 * t4", false)
  for (x, y) in ((6.2, 5.0), (8.6, 5.0)) {
    line((x + 0.65, y + 0.5), (x + 0.65, y), stroke: 0.9pt + accent, mark: arrow(accent))
  }
  content((6.85, 5.55), anchor: "south", text(fill: accent, small[a, b]))
  content((9.25, 5.55), anchor: "south", text(fill: accent, small[c, d]))
  line((6.85, 4.4), (6.85, 3.7), stroke: 0.9pt + ink, mark: arrow(ink))
  line((9.25, 4.4), (9.25, 3.7), stroke: 0.9pt + ink, mark: arrow(ink))
  line((7.5, 4.4), (8.6, 3.7), stroke: 0.9pt + ink, mark: arrow(ink))
  line((8.95, 4.4), (7.5, 3.7), stroke: 0.9pt + ink, mark: arrow(ink))
  line((6.85, 3.1), (7.7, 2.4), stroke: 0.9pt + ink, mark: arrow(ink))
  line((9.25, 3.1), (8.4, 2.4), stroke: 0.9pt + ink, mark: arrow(ink))
  content((8.05, 1.5), anchor: "north", mono[r])
  content((5.8, 0.95), anchor: "west", small[
    蓝色的两个节点一开始就可以同时执行，\ 程序顺序与那几个中间变量都不再有意义])
})
