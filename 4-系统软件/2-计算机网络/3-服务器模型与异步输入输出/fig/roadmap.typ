// 4.2.3 服务器模型与异步输入输出开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.12
  let gap = 0.57
  let W = 4 * bw + 3 * gap  // 14.19 cm

  unit(draw, (0, 5.05), (W, 5.98),
    align(center)[*本节核心追问*\
      #small[单台服务器如何在有限内存与核数下同时承载十万至百万并发长连接并保持低延迟高吞吐]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、并发服务器], [*阻塞线程与连接墙*],
      [单连接阻塞与慢客户端 \ 每连接线程与有界池 \ C10K 栈内存与切换墙]),
    (1 * (bw + gap), [二、事件多路复用], [*非阻塞与就绪通知*],
      [`O_NONBLOCK` 非阻塞语义 \ `poll` 扫描对比 `epoll` \ LT 与 ET 及多 Reactor]),
    (2 * (bw + gap), [三、内核异步完成], [*双环队列异步完成*],
      [文件阻塞与双系统调用 \ Proactor 异步完成语义 \ `io_uring` 共享双环队列]),
    (3 * (bw + gap), [四、异步编程模型], [*事件循环协程背压*],
      [回调嵌套与状态机拆解 \ 有栈与无栈协程 `async` \ 防阻塞循环与背压治理]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([事件\ 解耦], [异步\ 完成], [顺序\ 表达])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.03, 2.88), (x_to - 0.03, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[支撑高并发网络与推理服务])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*承上启下的高并发系统基座*\
      #small[承接进程线程（4.1）与套接字（4.2.2），支撑 Web 服务（4.2.4）与推理前端（8.2），衔接内核旁路（4.2.5）]],
    new: false, w: 0.85pt)
})
