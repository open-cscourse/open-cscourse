// select/poll 全集线性拷贝轮询对比 epoll 红黑树持久注册加就绪双向链表 O(1) 唤醒。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：select / poll
  rect((0, 0), (7.8, 6.6), radius: 0.14, fill: grey.lighten(55%), stroke: 0.75pt + bad.lighten(25%))
  content((3.9, 6.18), anchor: "center", text(fill: bad)[`select` / `poll` 全集扫描 $O(N)$])

  box_node(draw, (0.45, 4.25), (7.35, 5.60),
    [用户态监控数组（$N = 10000$）\ #tiny[内核无状态，每次重传全集]], bg: white, c: bad)
  box_node(draw, (0.45, 1.00), (7.35, 2.55),
    [内核线性遍历全部 $N$ 项\ #tiny[仅 $K = 3$ 活跃，空扫 9997 项]], bg: bad.lighten(92%), c: bad)

  line((2.55, 4.25), (2.55, 2.55), stroke: 0.85pt + bad, mark: arrow(bad))
  content((1.45, 3.40), anchor: "center", tiny(text(fill: bad)[全量拷贝]))
  line((5.25, 2.55), (5.25, 4.25), stroke: 0.85pt + bad, mark: arrow(bad))
  content((6.35, 3.40), anchor: "center", tiny(text(fill: bad)[再扫 $N$ 项]))
  content((3.9, 0.45), anchor: "center", tiny(text(fill: bad)[开销随总连接基数 $N$ 线性增长]))

  // 右栏：epoll
  rect((8.4, 0), (17.6, 6.6), radius: 0.14, fill: grey.lighten(55%), stroke: 0.75pt + accent.lighten(15%))
  content((13.0, 6.18), anchor: "center", text(fill: accent)[`epoll` 红黑树加就绪链表 $O(K)$])

  box_node(draw, (8.75, 4.25), (12.65, 5.60),
    [内核红黑树监控集\ #tiny[`epoll_ctl` 增删 $O(log N)$]], bg: white, c: accent)
  box_node(draw, (8.75, 1.00), (12.65, 2.55),
    [网卡软中断到达\ #tiny[`ep_poll_callback` 回调]], bg: accent.lighten(90%), c: accent)
  box_node(draw, (13.45, 1.00), (17.25, 2.55),
    [双向就绪链表\ #tiny[$O(1)$ 入队 $K$ 个活跃项]], bg: accent.lighten(90%), c: accent)
  box_node(draw, (13.45, 4.25), (17.25, 5.60),
    [`epoll_wait` 收获\ #tiny[直取 $K$ 项，复杂度 $O(K)$]], bg: white, c: ok_col)

  line((10.70, 4.25), (10.70, 2.55), stroke: (paint: ink.lighten(30%), thickness: 0.75pt, dash: "dashed"), mark: arrow(ink.lighten(30%)))
  content((10.70, 3.40), anchor: "center", tiny[挂回调])
  line((12.65, 1.78), (13.45, 1.78), stroke: 0.85pt + accent, mark: arrow(accent))
  line((15.35, 2.55), (15.35, 4.25), stroke: 0.85pt + ok_col, mark: arrow(ok_col))
  content((13.0, 0.45), anchor: "center", tiny(text(fill: accent)[空闲连接零拷贝零扫描]))
})
