// 第 3 步：递归分治里的派生与汇合。线程沿最左的那条路一直往下走，
// 每到一个节点就把右半推进自己的队尾（蓝色），粒度阈值以下不再派生（灰色三角）。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let node(x, y, lab, new: false) = {
    circle((x, y), radius: 0.3, stroke: 1pt + (if new { accent } else { ink }),
      fill: if new { accent.lighten(85%) } else { grey })
    content((x, y), tiny(lab))
  }
  // 左：递归树
  node(2.2, 4.0, [512])
  node(1.2, 3.0, [256])
  node(3.4, 3.0, [256], new: true)
  node(0.6, 2.0, [128])
  node(2.0, 2.0, [128], new: true)
  node(0.3, 1.0, [64])
  node(1.2, 1.0, [64], new: true)
  for (a, b) in ((((2.2, 4.0)), ((1.2, 3.0))), (((2.2, 4.0)), ((3.4, 3.0))),
                 (((1.2, 3.0)), ((0.6, 2.0))), (((1.2, 3.0)), ((2.0, 2.0))),
                 (((0.6, 2.0)), ((0.3, 1.0))), (((0.6, 2.0)), ((1.2, 1.0)))) {
    line(a, b, stroke: 0.7pt + ink)
  }
  // 粒度阈值以下：整棵子树自己做完
  line((0.0, 0.55), (0.6, 0.55), stroke: 0.7pt + ink)
  line((0.0, 0.55), (0.3, 0.75), stroke: 0.7pt + ink)
  line((0.6, 0.55), (0.3, 0.75), stroke: 0.7pt + ink)
  content((0.3, 0.3), anchor: "north", tiny[阈值以下串行做完])
  content((2.2, 4.45), anchor: "south", small[递归树，节点上的数字是这一段有多少个单元])
  content((3.8, 3.0), anchor: "west", tiny(text(fill: accent)[派生出去的右半]))
  content((1.6, 3.55), anchor: "west", tiny[自己继续做左半])
  // 右：队列的样子
  let qx = 6.6
  rect((qx, 0.9), (qx + 2.0, 4.0), radius: 0.1, stroke: 1pt + accent, fill: accent.lighten(94%))
  for (j, lab) in ((0, [64 个单元]), (1, [128 个单元]), (2, [256 个单元])) {
    rect((qx + 0.15, 1.1 + j * 0.9), (qx + 1.85, 1.1 + j * 0.9 + 0.68), radius: 0.06,
      stroke: 0.5pt + ink, fill: white)
    content((qx + 1.0, 1.44 + j * 0.9), tiny(lab))
  }
  content((qx + 1.0, 4.12), anchor: "south", small[这条线程的双端队列])
  content((qx + 2.1, 3.44), anchor: "west", tiny(text(fill: accent)[队头上是最早派生的最大一块])
  )
  content((qx + 2.1, 1.44), anchor: "west", tiny[队尾上是最晚派生的最小一块])
  content((qx + 2.1, 2.44), anchor: "west", tiny[小偷从队头拿走最大的那块])
  content((0, 0.0), anchor: "north-west", box(width: 13cm, small[
    先派生右半再自己做左半，这条线程于是沿着最左的那条路往下走，
    队列里从队头到队尾依次是越来越小的段。小偷从队头拿，一次就拿到剩下最大的一块，
    因此偷的次数少；主人从队尾拿，取到的是刚刚派生、数据还在缓存里的那一块。]))
})
