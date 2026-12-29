// 每连接一线程阻塞睡眠栈内存膨胀对比非阻塞事件驱动加有界线程池。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：每连接一线程
  rect((0, 0), (8.4, 6.6), radius: 0.14, fill: grey.lighten(55%), stroke: 0.75pt + bad.lighten(25%))
  content((4.2, 6.18), anchor: "center", text(fill: bad)[每连接一线程（100K ≈ 197 GiB）])

  box_node(draw, (0.35, 4.30), (4.65, 5.65),
    [线程 1 阻塞 `recv`\ #tiny[2 MiB + 16 KiB 双栈]], bg: bad.lighten(92%), c: bad)
  box_node(draw, (0.35, 2.65), (4.65, 4.00),
    [线程 2 阻塞 `recv`\ #tiny[静默睡眠占满栈空间]], bg: bad.lighten(92%), c: bad)
  box_node(draw, (0.35, 1.00), (4.65, 2.35),
    [线程 100K 阻塞 `recv`\ #tiny[独立双栈常驻物理页]], bg: bad.lighten(92%), c: bad)

  box_node(draw, (5.30, 1.45), (8.05, 5.20),
    [内核调度器\ #v(3pt) #tiny[高频切换\ 冲刷缓存\ 互斥锁争用]], bg: white, c: bad)

  line((4.65, 4.98), (5.30, 4.30), stroke: 0.8pt + bad, mark: arrow(bad))
  line((4.65, 3.32), (5.30, 3.32), stroke: 0.8pt + bad, mark: arrow(bad))
  line((4.65, 1.68), (5.30, 2.35), stroke: 0.8pt + bad, mark: arrow(bad))
  content((4.2, 0.45), anchor: "center", tiny(text(fill: bad)[栈内存与切换随总连接数失控]))

  // 右栏：事件驱动加有界线程池
  rect((9.0, 0), (17.6, 6.6), radius: 0.14, fill: grey.lighten(55%), stroke: 0.75pt + accent.lighten(15%))
  content((13.3, 6.18), anchor: "center", text(fill: accent)[非阻塞事件驱动（100K < 1 GiB）])

  box_node(draw, (9.35, 3.55), (12.90, 5.60),
    [100K 非阻塞连接\ #v(2pt) #tiny[剥离私有栈\ 4 KiB 会话帧]], bg: accent.lighten(90%), c: accent)
  box_node(draw, (13.60, 3.55), (17.25, 5.60),
    [单线程事件循环\ #v(2pt) #tiny[仅唤醒就绪项\ 零锁串行收发]], bg: white, c: accent)
  box_node(draw, (9.35, 1.00), (17.25, 2.70),
    [固定工作池 $M$ + 有界队列 $Q$\ #v(2pt) #tiny[卸载重计算，满额即拒准入保护]], bg: accent.lighten(92%), c: accent)

  line((12.90, 4.58), (13.60, 4.58), stroke: 0.85pt + accent, mark: arrow(accent))
  line((15.42, 3.55), (15.42, 2.70), stroke: 0.85pt + accent, mark: arrow(accent))
  content((13.3, 0.45), anchor: "center", tiny(text(fill: accent)[空闲连接零栈开销，仅调度活跃项]))
})
