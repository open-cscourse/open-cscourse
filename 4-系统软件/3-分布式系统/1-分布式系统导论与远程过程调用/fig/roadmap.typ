// 4.3.1 分布式系统导论与远程过程调用开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.12
  let gap = 0.57
  let W = 4 * bw + 3 * gap  // 14.19 cm

  unit(draw, (0, 5.05), (W, 6.00),
    align(center)[*异步网络与独立部分失效下跨机协同的核心矛盾与设计追问*\
      #small[如何在无共享内存、无全局精确时钟且超时存在二义性的节点间实现高效安全的远程过程调用]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、动因与本质挑战], [*部分失效与超时歧义*],
      [横向扩展与物理容灾 \ 无共享内存与时钟漂移 \ 超时二义性与故障谱系]),
    (1 * (bw + gap), [二、RPC 与序列化], [*存根生成与二进制帧*],
      [接口定义语言与存根层 \ 指针隔离与字节序差异 \ TLV 变长编码与演进]),
    (2 * (bw + gap), [三、故障调用语义], [*幂等性与滑动去重表*],
      [位置透明性迷思辨析 \ 至少一次与重复副作用 \ 请求序号与持久化去重]),
    (3 * (bw + gap), [四、高性能运行时], [*连接复用与全链路韧性*],
      [单连接乱序多路流水线 \ 服务发现与二选一均衡 \ 截止时间传递与全抖动]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([跨机\ 抽象], [容错\ 契约], [规模\ 治理])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.03, 2.88), (x_to - 0.03, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[支撑复制、共识与分布式存储])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*承接传输层字节流分帧与事件驱动并发，奠定全章分布式协议通信基石*\
      #small[承接第 4.2.2 节流式分帧、第 4.2.3 节异步事件与第 4.2.4 节 HTTP/2，服务第 4.3.2 至 4.3.10 节状态机与集群]],
    new: false, w: 0.85pt)
})
