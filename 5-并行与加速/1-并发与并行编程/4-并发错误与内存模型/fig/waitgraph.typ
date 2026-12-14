// 第 3 步：两张图各记什么。等待图的结点是线程，边是“我阻塞在它手里的锁上”，
// 环只在死锁真的形成时才闭合；锁序图的结点是锁，边是“有线程持有 a 时又去要 b”，
// 一条线程走过就留下，因此在没有并发的那次执行里照样成环。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let pair(x, y, a, b, la, lb, col) = {
    box_(draw, (x - 0.75, y + 0.55), (x + 0.75, y + 1.05), tiny(a), col: accent)
    box_(draw, (x - 0.75, y - 1.05), (x + 0.75, y - 0.55), tiny(b), col: good)
    bezier((x - 0.3, y + 0.55), (x - 0.3, y - 0.55), (x - 1.15, y), stroke: 1pt + col,
      mark: arrow(col))
    bezier((x + 0.3, y - 0.55), (x + 0.3, y + 0.55), (x + 1.15, y), stroke: 1pt + col,
      mark: arrow(col))
    content((x - 1.25, y), anchor: "east", text(size: 5.5pt, fill: col, la))
    content((x + 1.25, y), anchor: "west", text(size: 5.5pt, fill: col, lb))
  }
  content((2.6, 2.3), anchor: "south", small[等待图：结点是线程])
  pair(2.6, 1.0, [线程 T0], [线程 T1], [阻塞在\ 锁 1 上], [阻塞在\ 锁 0 上], warn)
  content((2.6, -0.45), anchor: "north", align(center, tiny[
    这条环只有在两条线程都已经动不了的\ 那一刻才闭合。实测它在第 50 轮上下\
    报出来，用时不到一毫秒。]))
  line((5.6, 2.3), (5.6, -1.4), stroke: (paint: luma(190), dash: "dashed"))
  content((9.0, 2.3), anchor: "south", small[锁序图：结点是锁])
  pair(9.0, 1.0, [锁 0], [锁 1], [有人持有 0\ 又去要 1], [有人持有 1\ 又去要 0], accent)
  content((9.0, -0.45), anchor: "north", align(center, tiny[
    两条边各由一条线程单独留下。实测让\ 两条线程先后运行、一次死锁也没发生，\
    40 万轮跑完，环照样报了出来。]))
})
