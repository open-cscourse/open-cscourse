// 4.2.4 Web 与应用层开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.12
  let gap = 0.57
  let W = 4 * bw + 3 * gap  // 14.19 cm

  unit(draw, (0, 5.05), (W, 5.98),
    align(center)[*全球规模 Web 应用层的核心架构矛盾与设计追问*\
      #small[如何在广域高延迟与中间盒网络上达成低延迟域名寻址、高并发多路传输、高效服务交付与边缘缓存加速]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、DNS 分层寻址], [*树状授权与多级缓存*],
      [根与顶级域权威分层 \ 递归与迭代协同查询 \ 别名间接层与 TTL 缓存]),
    (1 * (bw + gap), [二、HTTP 四代演进], [*多路复用与阻塞消解*],
      [无状态方法与幂等语义 \ 应用层与传输层队头阻塞 \ QUIC 独立流与快速建连]),
    (2 * (bw + gap), [三、Web 服务与流式], [*内核零拷贝与持久池*],
      [页缓存 sendfile 零拷贝 \ 常驻进程协程池网关 \ WebSocket 与 SSE 推送]),
    (3 * (bw + gap), [四、代理缓存中间盒], [*边缘卸载与僵化突围*],
      [反向代理七层网关治理 \ ETag 条件校验与 CDN \ 协议僵化与 UDP 加密]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([定位\ 端点], [连接\ 服务], [全球\ 分发])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.03, 2.88), (x_to - 0.03, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[支撑云架构与推理服务])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*承接传输层协议与异步多路复用，支撑分布式云网站、安全协议与大模型在线服务*\
      #tiny[承接第 1.1 节间接层、第 4.2.2 节传输层与第 4.2.3 节事件驱动，衔接第 4.3.8 节云架构、第 8.2 节推理服务与第 9.1.4 节安全协议]],
    new: false, w: 0.85pt)
})
