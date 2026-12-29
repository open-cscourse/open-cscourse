// 事件循环非阻塞卸载铁律与慢消费者高低水位线迟滞写缓冲背压闭环。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 上半区：严禁阻塞事件循环铁律
  rect((0, 4.00), (17.6, 6.80), radius: 0.14, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((8.8, 6.40), anchor: "center", [铁律一：事件循环严禁同步阻塞，耗时计算须卸载])

  box_node(draw, (0.40, 4.35), (5.40, 5.85),
    [单线程事件循环\ #tiny[托管同核万级协程]], bg: accent.lighten(90%), c: accent)
  box_node(draw, (6.20, 4.35), (11.10, 5.85),
    [非阻塞套接字收发\ #tiny[遇 `EAGAIN` 即刻返回]], bg: white, c: ok_col)
  box_node(draw, (12.10, 4.35), (17.20, 5.85),
    [后台执行器池\ #tiny[`run_in_executor` 卸载]], bg: white, c: ink)

  line((5.40, 5.10), (6.20, 5.10), stroke: 0.85pt + ok_col, mark: arrow(ok_col))
  line((11.10, 5.10), (12.10, 5.10), stroke: (paint: ink, thickness: 0.8pt, dash: "dashed"), mark: arrow(ink))

  // 下半区：高低水位线迟滞写缓冲背压闭环
  rect((0, 0), (17.6, 3.65), radius: 0.14, fill: grey.lighten(55%), stroke: 0.75pt + accent.lighten(15%))
  content((8.8, 3.25), anchor: "center", text(fill: accent)[铁律二：慢消费者高低水位线写缓冲背压闭环])

  box_node(draw, (0.40, 1.25), (4.20, 2.75),
    [上游生产协程\ #tiny[`write` + `await drain`]], bg: white, c: accent)
  box_node(draw, (5.00, 1.25), (12.40, 2.75),
    [有界写缓冲（低 16 KiB .. 高 64 KiB）\ #tiny[双阈值迟滞区间防抖动唤醒]], bg: accent.lighten(90%), c: accent)
  box_node(draw, (13.20, 1.25), (17.20, 2.75),
    [慢客户端零窗口\ #tiny[`send` 满返 `EAGAIN`]], bg: bad.lighten(92%), c: bad)

  line((4.20, 2.00), (5.00, 2.00), stroke: 0.85pt + accent, mark: arrow(accent))
  line((12.40, 2.00), (13.20, 2.00), stroke: 0.85pt + bad, mark: arrow(bad))

  line((8.70, 1.25), (8.70, 0.60), (2.30, 0.60), (2.30, 1.25), stroke: 0.85pt + bad, mark: arrow(bad))
  content((8.8, 0.28), anchor: "center", tiny(text(fill: bad)[积压 >= 64 KiB 挂起生产；排空 <= 16 KiB 再恢复]))
})
