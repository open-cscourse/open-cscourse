// 水平触发 LT 重复通知与边缘触发 ET 循环读至 EAGAIN 防饥饿边界。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 上泳道：水平触发 LT
  rect((0, 3.70), (17.6, 6.75), radius: 0.14, fill: grey.lighten(55%), stroke: 0.75pt + accent.lighten(15%))
  content((8.8, 6.35), anchor: "center", text(fill: accent)[水平触发（LT）：接收缓冲非空即在后续轮次重复唤醒])

  box_node(draw, (0.40, 4.10), (4.30, 5.75),
    [报文到达 8 KiB\ #tiny[首轮 `epoll_wait` 唤醒]], bg: white, c: accent)
  box_node(draw, (5.10, 4.10), (9.20, 5.75),
    [单次 `recv` 读 4 KiB\ #tiny[内核缓冲仍残留 4 KiB]], bg: accent.lighten(90%), c: accent)
  box_node(draw, (10.00, 4.10), (17.20, 5.75),
    [次轮 `epoll_wait` 再次通知\ #tiny[水平未归零自动重入就绪链表，安全读完剩余 4 KiB]], bg: white, c: ok_col)

  line((4.30, 4.92), (5.10, 4.92), stroke: 0.85pt + accent, mark: arrow(accent))
  line((9.20, 4.92), (10.00, 4.92), stroke: 0.85pt + ok_col, mark: arrow(ok_col))

  // 下泳道：边缘触发 ET
  rect((0, 0), (17.6, 3.35), radius: 0.14, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((8.8, 2.98), anchor: "center", [边缘触发（ET，`EPOLLET`）：仅在状态跳变瞬间通知一次])

  box_node(draw, (0.40, 0.55), (4.30, 2.35),
    [缓冲空变非空 8 KiB\ #tiny[跳变唤醒 1 次]], bg: white, c: ink)

  box_node(draw, (5.30, 1.55), (17.20, 2.60),
    [错误：单次仅读 4 KiB 即返回 -> 残留 4 KiB 无新包跳变，永久滞留饥饿], bg: bad.lighten(92%), c: bad)
  box_node(draw, (5.30, 0.25), (17.20, 1.30),
    [铁律：`O_NONBLOCK` 下循环 `recv` 直至捕获 `EAGAIN` 抽干全部字节], bg: accent.lighten(90%), c: ok_col)

  line((4.30, 1.85), (5.30, 2.07), stroke: 0.85pt + bad, mark: arrow(bad))
  line((4.30, 1.05), (5.30, 0.77), stroke: 0.85pt + ok_col, mark: arrow(ok_col))
})
