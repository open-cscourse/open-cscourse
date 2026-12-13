// 第 4 步：引用计数在环上泄漏。上面一条链在外界放手之后逐个归零，级联释放干净；
// 下面一个环上每个节点都被环里的另一个节点指着，计数停在 1，谁也降不到零。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let node(x, y, label, c) = {
    circle((x, y), radius: 0.36, stroke: 0.9pt + c, fill: c.lighten(90%))
    content((x, y), tiny(text(fill: c, label)))
  }
  // 上：一条链，外界放手之后全部回收
  content((0, 3.5), anchor: "west", tiny[一条链：外界放手之后，计数逐个归零])
  node(1.0, 2.7, [`rc`=1], ink)
  node(2.6, 2.7, [`rc`=1], ink)
  node(4.2, 2.7, [`rc`=1], ink)
  for x in (1.0, 2.6) { line((x + 0.38, 2.7), (x + 1.22, 2.7), stroke: 0.8pt + ink, mark: arrow(ink)) }
  line((0.1, 3.1), (0.75, 2.88), stroke: 0.8pt + ink, mark: arrow(ink))
  content((0.05, 3.15), anchor: "south-east", tiny[外界的引用])
  content((5.0, 2.7), anchor: "west",
    tiny[放手后头节点归零，释放它时又给\ 下一个减一，一路级联到尾，一个不剩])
  // 下：一个环，外界放手之后谁也不归零
  content((0, 1.6), anchor: "west", tiny(text(fill: warn)[一个环：外界放手之后，计数全停在 1]))
  node(1.6, 0.7, [`rc`=1], warn)
  node(3.3, 0.7, [`rc`=1], warn)
  node(2.45, -0.5, [`rc`=1], warn)
  line((1.98, 0.7), (2.92, 0.7), stroke: 0.9pt + warn, mark: arrow(warn))
  line((3.15, 0.41), (2.7, -0.2), stroke: 0.9pt + warn, mark: arrow(warn))
  line((2.2, -0.2), (1.75, 0.41), stroke: 0.9pt + warn, mark: arrow(warn))
  line((0.1, 1.25), (1.3, 0.92), stroke: 0.8pt + ink)
  content((0.05, 1.3), anchor: "south-east", tiny[外界的引用已放弃])
  content((0.65, 0.95), anchor: "north-west", tiny(text(fill: warn)[✕]))
  content((4.4, 0.4), anchor: "west",
    tiny[实测：一千个节点围成一个环，外界放手之后\ 一个字节也收不回来，48000 字节就此泄漏；\ 在同一块堆上跑一次标记清除，48000 字节全部回收])
})
