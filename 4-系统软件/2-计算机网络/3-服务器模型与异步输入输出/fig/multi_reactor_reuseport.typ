// 主从多 Reactor 线程池分工与 SO_REUSEPORT 内核哈希无锁分流对比。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：主从多 Reactor
  rect((0, 0), (9.8, 6.8), radius: 0.14, fill: grey.lighten(55%), stroke: 0.75pt + accent.lighten(15%))
  content((4.90, 6.38), anchor: "center", text(fill: accent)[主从多 Reactor 加工作线程池])

  box_node(draw, (0.30, 2.35), (2.45, 4.75),
    [主 Reactor\ #v(2pt) #tiny[`accept` 握手\ 轮询派发]], bg: white, c: accent)
  box_node(draw, (3.00, 3.85), (6.75, 5.65),
    [从 Reactor 1 (核 1)\ #tiny[核本地 `epoll` 收发]], bg: accent.lighten(90%), c: accent)
  box_node(draw, (3.00, 1.45), (6.75, 3.25),
    [从 Reactor 2 (核 2)\ #tiny[核本地 `epoll` 收发]], bg: accent.lighten(90%), c: accent)
  box_node(draw, (7.30, 2.05), (9.50, 5.05),
    [工作池\ #v(2pt) #tiny[跑重计算\ 回投写队列]], bg: white, c: ink)

  line((2.45, 4.05), (3.00, 4.75), stroke: 0.8pt + accent, mark: arrow(accent))
  line((2.45, 3.05), (3.00, 2.35), stroke: 0.8pt + accent, mark: arrow(accent))
  line((6.75, 4.75), (7.30, 4.10), stroke: 0.8pt + ink, mark: arrow(ink))
  line((6.75, 2.35), (7.30, 3.00), stroke: 0.8pt + ink, mark: arrow(ink))
  content((4.90, 0.55), anchor: "center", tiny[连接绑核串行读写，零会话锁争用])

  // 右栏：SO_REUSEPORT
  rect((10.2, 0), (17.6, 6.8), radius: 0.14, fill: grey.lighten(55%), stroke: 0.75pt + ok_col.lighten(15%))
  content((13.9, 6.38), anchor: "center", text(fill: ok_col)[`SO_REUSEPORT` 内核分流])

  box_node(draw, (10.50, 2.35), (13.45, 4.75),
    [四元组哈希\ #v(2pt) #tiny[多独立监听\ 全连接队列]], bg: white, c: ok_col)
  box_node(draw, (14.05, 3.85), (17.30, 5.65),
    [工作进程 1\ #tiny[独立 `accept` + `epoll`]], bg: ok_col.lighten(90%), c: ok_col)
  box_node(draw, (14.05, 1.45), (17.30, 3.25),
    [工作进程 2\ #tiny[独立 `accept` + `epoll`]], bg: ok_col.lighten(90%), c: ok_col)

  line((13.45, 4.05), (14.05, 4.75), stroke: 0.8pt + ok_col, mark: arrow(ok_col))
  line((13.45, 3.05), (14.05, 2.35), stroke: 0.8pt + ok_col, mark: arrow(ok_col))
  content((13.9, 0.55), anchor: "center", tiny[消除单监听队列锁与惊群唤醒])
})
