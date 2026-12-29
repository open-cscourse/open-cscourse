// 3.5.4 共享物理链路的多虚拟通道队列绕过队头阻塞
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：单 FIFO 队列队头阻塞
  rect((0, 0), (8.4, 5.8), radius: 0.14, fill: bad.lighten(95%), stroke: 0.7pt + bad.lighten(30%))
  content((4.2, 5.38), anchor: "center", small(text(fill: bad)[单 FIFO 队列遭遇队头阻塞]))

  line((0.35, 3.55), (1.15, 3.55), stroke: 1.05pt + ink, mark: arrow(ink))
  boxnode(draw, (1.20, 2.95), (3.15, 4.15), tiny[后包 B\ 去北口], bg: okcol.lighten(88%), c: okcol)
  boxnode(draw, (3.25, 2.95), (5.20, 4.15), tiny(text(fill: bad)[队头 A\ 卡东口]), bg: bad.lighten(85%), c: bad)

  boxnode(draw, (5.95, 3.78), (8.05, 4.80), tiny(text(fill: bad)[东输出口\ 信用为 0 停发]), bg: white, c: bad)
  boxnode(draw, (5.95, 2.30), (8.05, 3.32), tiny(text(fill: okcol)[北输出口\ 空闲却饥饿]), bg: white, c: okcol)
  line((5.22, 3.75), (5.92, 4.25), stroke: (paint: bad, thickness: 1.0pt, dash: "dashed"), mark: arrow(bad))

  boxnode(draw, (0.35, 0.35), (8.05, 1.75),
    tiny[包 B 被停顿的队头包 A 挡在同一队列内\ 单 FIFO 均匀流量饱和吞吐跌至约 58.6%],
    bg: white, c: bad)

  // 右栏：多虚拟通道解耦与协议虚拟网络隔离
  rect((8.8, 0), (17.4, 5.8), radius: 0.14, fill: okcol.lighten(95%), stroke: 0.7pt + okcol.lighten(30%))
  content((13.1, 5.38), anchor: "center", small(text(fill: okcol)[多虚拟通道超车并发与协议隔离]))

  line((9.15, 3.55), (9.95, 3.55), stroke: 1.05pt + ink, mark: arrow(ink))
  boxnode(draw, (10.00, 3.78), (13.85, 4.80), tiny(text(fill: bad)[VC0：包 A 原地等东口信用]), bg: bad.lighten(90%), c: bad)
  boxnode(draw, (10.00, 2.30), (13.85, 3.32), tiny(text(fill: okcol)[VC1：包 B 赢仲裁直通北口]), bg: okcol.lighten(86%), c: okcol)

  boxnode(draw, (14.65, 3.78), (17.05, 4.80), tiny[东口暂停], bg: white, c: bad)
  boxnode(draw, (14.65, 2.30), (17.05, 3.32), tiny(text(fill: okcol)[北口满速发 B]), bg: white, c: okcol)
  line((13.88, 2.81), (14.62, 2.81), stroke: 1.1pt + okcol, mark: arrow(okcol))

  boxnode(draw, (9.15, 0.35), (17.05, 1.75),
    tiny[时分复用单条物理线绕过拥塞队列\ 请求与响应分置 VN0/VN2 根除端点协议互锁],
    bg: white, c: okcol)
})
